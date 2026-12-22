// Cordelia for the GNOME top bar: the Mac menu's twin. It draws menuTree.js as
// a native menu and holds no state of its own. It asks the node again every
// few seconds and whenever the menu opens.

import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Pango from 'gi://Pango';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

import {Actions} from './actions.js';
import {MARK, buildMenu, enabled, maySize} from './menuTree.js';
import {model} from './model.js';

const REFRESH_SECONDS = 10;
/// Of 255: the icon while nothing is passed on, and the second line of a row.
const DIMMED = 128;
const DETAIL = 180;

/// The icon theme's name for each of the Mac menu's symbols.
const ICONS = {
    'circle.fill': 'media-record-symbolic',
    'envelope': 'mail-read-symbolic',
    'envelope.badge': 'mail-unread-symbolic',
    'arrow.triangle.2.circlepath': 'emblem-synchronizing-symbolic',
    'person.2.fill': 'system-users-symbolic',
    'exclamationmark.triangle': 'dialog-warning-symbolic',
    'exclamationmark.triangle.fill': 'dialog-warning-symbolic',
    'icloud.slash': 'network-offline-symbolic',
};

const Indicator = GObject.registerClass(
class CordeliaIndicator extends PanelMenu.Button {
    _init(extension) {
        super._init(0.5, 'Cordelia');
        this._actions = new Actions({
            version: extension.metadata['version-name'],
            changed: () => this._refresh(),
        });
        this._drawing = '';
        this._shown = '';
        this._open = null;
        this._asked = 0;

        const box = new St.BoxLayout({style_class: 'panel-status-indicators-box'});
        this._mark = new St.Icon({style_class: 'system-status-icon'});
        this._sign = new St.Icon({style_class: 'system-status-icon cordelia-sign', visible: false});
        box.add_child(this._mark);
        box.add_child(this._sign);
        this.add_child(box);
        this._mark.connect('style-changed', () => this._colourMark());

        const file = extension.dir.get_child('cordelia-mark.svg');
        file.load_contents_async(null, (_, result) => {
            try {
                this._drawing = new TextDecoder().decode(file.load_contents_finish(result)[1]);
            } catch (e) {
                console.warn(`Cordelia: the mark could not be read: ${e.message}`);
            }
            if (!this._actions.stopped)
                this._colourMark();
        });

        this.menu.connect('open-state-changed', (_, open) => {
            if (open)
                this._refresh(true);
        });
        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, REFRESH_SECONDS, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    destroy() {
        GLib.source_remove(this._timer);
        this._actions.destroy();
        super.destroy();
    }

    /// Asks the node, beside the shell, and draws what it says. The size of
    /// what this device stores is read only when the menu opens, and only
    /// where the status just read allows it (see `maySize`).
    async _refresh(sizes = false) {
        const asked = ++this._asked;
        const config = await this._actions.config();
        const m = model(await this._actions.status(config.command), GLib.get_home_dir());
        const storedBytes = sizes && maySize(m) ? await this._actions.storedBytes(config.command) : null;
        // Switched off in the meantime, or a later question was asked.
        if (this._actions.stopped || asked !== this._asked)
            return;
        this._draw(buildMenu(m, {config, home: GLib.get_home_dir(), storedBytes}));
    }

    _draw(tree) {
        const sign = tree.symbol !== MARK ? tree.symbol : tree.bubble ? 'envelope.badge' : null;
        this._sign.visible = sign !== null;
        if (sign)
            this._sign.icon_name = ICONS[sign];
        if (tree.urgent)
            this._sign.add_style_class_name('cordelia-urgent');
        else
            this._sign.remove_style_class_name('cordelia-urgent');
        this._mark.opacity = this._sign.opacity = tree.dimmed ? DIMMED : 255;
        this.accessible_name = tree.tooltip;

        // The rows are drawn again only where they changed, and never under a
        // person's hand: with a submenu open, they wait for the menu to open again.
        const rows = JSON.stringify(tree.rows);
        if (rows === this._shown || (this.menu.isOpen && this._open?.isOpen))
            return;
        this._shown = rows;
        this._open = null;
        this.menu.removeAll();
        this._addRows(this.menu, tree.rows, 0);
    }

    /// The mark is stroked in currentColor. It is given the bar's own colour in
    /// that word's place, as Mark.qml gives it.
    _colourMark() {
        if (!this._drawing || !this._mark.get_stage())
            return;
        const c = this._mark.get_theme_node().get_foreground_color();
        const hex = `#${[c.red, c.green, c.blue].map(v => v.toString(16).padStart(2, '0')).join('')}`;
        if (hex === this._colour)
            return;
        this._colour = hex;
        const svg = this._drawing.replaceAll('currentColor', hex);
        this._mark.gicon = Gio.BytesIcon.new(new GLib.Bytes(new TextEncoder().encode(svg)));
    }

    _addRows(menu, rows, depth) {
        // One submenu is open at a time at each depth, as the shell has it at
        // the first. The shell takes a submenu in a submenu for its sibling,
        // and would close the outer one: this keeps the two apart.
        let opened = null;
        const level = {
            _setOpenedSubMenu: submenu => {
                if (submenu && opened !== submenu)
                    opened?.close(true);
                opened = submenu;
            },
        };
        for (const row of rows) {
            if (row.separator) {
                menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
                continue;
            }
            const item = row.children?.length ? this._submenu(row, depth, level) : this._row(row, depth);
            menu.addMenuItem(item);
            if (row.children?.length)
                this._addRows(item.menu, row.children, depth + 1);
        }
    }

    _submenu(row, depth, level) {
        const item = new PopupMenu.PopupSubMenuMenuItem(row.title, Boolean(row.symbol));
        if (row.symbol)
            item.icon.icon_name = ICONS[row.symbol];
        if (row.tone)
            item.label.add_style_class_name(`cordelia-${row.tone}`);
        if (depth > 0)
            item._getTopMenu = () => level;
        else
            item.menu.connect('open-state-changed', (menu, open) => {
                if (open)
                    this._open = menu;
            });
        return item;
    }

    _row(row, depth) {
        // The shell greys a row that is not reactive: that is for a line that
        // only informs. Any other row that does nothing is drawn as text.
        const item = new PopupMenu.PopupBaseMenuItem({
            reactive: row.tone !== 'info', activate: enabled(row), hover: enabled(row), can_focus: enabled(row),
        });
        if (row.checked !== undefined)
            item.setOrnament(row.checked ? PopupMenu.Ornament.CHECK : PopupMenu.Ornament.NONE);
        if (row.symbol) {
            const style = `popup-menu-icon${row.tint ? ` cordelia-dot cordelia-${row.tint}` : ''}`;
            item.add_child(new St.Icon({icon_name: ICONS[row.symbol], style_class: style}));
        }
        const text = new St.BoxLayout({vertical: true, x_expand: true, y_align: Clutter.ActorAlign.CENTER});
        const title = this._label(row.full ?? row.title, row.tone ? `cordelia-${row.tone}` : '');
        text.add_child(title);
        // The top bar has no tooltips: in a submenu, what the Mac menu says on
        // hovering is a second line.
        const second = row.subtitle ?? (depth > 0 && !row.full ? row.tip : undefined);
        if (second) {
            const detail = this._label(second, 'cordelia-detail');
            detail.opacity = DETAIL;
            text.add_child(detail);
        }
        item.add_child(text);
        item.label_actor = title;
        if (row.act) {
            item.connect('activate', () => {
                this._actions.perform(row.act).catch(e => console.warn(`Cordelia: ${e.message}`));
            });
        }
        return item;
    }

    _label(text, style) {
        const made = new St.Label({text, style_class: `cordelia-text ${style}`});
        made.clutter_text.set({
            line_wrap: true, line_wrap_mode: Pango.WrapMode.WORD_CHAR, ellipsize: Pango.EllipsizeMode.NONE,
        });
        return made;
    }
});

export default class CordeliaExtension extends Extension {
    enable() {
        this._indicator = new Indicator(this);
        Main.panel.addToStatusArea(this.uuid, this._indicator);
    }

    disable() {
        this._indicator?.destroy();
        this._indicator = null;
    }
}
