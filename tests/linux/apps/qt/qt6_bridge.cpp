// Minimal `extern "C"` ABI bridge between Blood (`donor_qt.blood`) and Qt 6 C++ widgets.
// All CLI flags, JSONL logging, watch/state/control logic, page definitions, and event
// dispatch live in Blood; this file only crosses the C++ ABI boundary (mangled methods,
// Qt signals, and virtual overrides for QObject::eventFilter, QWidget::event, and
// QListWidget::startDrag / dropEvent).

#include <cstdint>
#include <cstdlib>
#include <cstring>

#include <QAbstractButton>
#include <QAbstractItemView>
#include <QApplication>
#include <QButtonGroup>
#include <QCheckBox>
#include <QComboBox>
#include <QDropEvent>
#include <QEvent>
#include <QInputDevice>
#include <QInputEvent>
#include <QIntValidator>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMouseEvent>
#include <QObject>
#include <QPlainTextEdit>
#include <QPoint>
#include <QPointF>
#include <QPushButton>
#include <QRadioButton>
#include <QRect>
#include <QScrollArea>
#include <QScrollBar>
#include <QSinglePointEvent>
#include <QSlider>
#include <QSpinBox>
#include <QString>
#include <QTimer>
#include <QWheelEvent>
#include <QWidget>
#include <QtGlobal>

namespace {

static char *dup_qstring(const QString &s) {
    QByteArray utf8 = s.toUtf8();
    char *out = static_cast<char *>(std::malloc(static_cast<size_t>(utf8.size()) + 1));
    if (!out) return nullptr;
    std::memcpy(out, utf8.constData(), static_cast<size_t>(utf8.size()));
    out[utf8.size()] = '\0';
    return out;
}

static int32_t map_qt_button(Qt::MouseButton b) {
    switch (b) {
        case Qt::LeftButton: return 0;
        case Qt::RightButton: return 1;
        case Qt::MiddleButton: return 2;
        default: return 9;
    }
}

static uint32_t map_qt_modifiers(Qt::KeyboardModifiers m) {
    uint32_t bits = 0;
    if (m & Qt::ShiftModifier) bits |= 1u;
    if (m & Qt::ControlModifier) bits |= 2u;
    if (m & Qt::AltModifier) bits |= 4u;
    if (m & Qt::MetaModifier) bits |= 8u;
    return bits;
}

struct Qt6InputEventC {
    uint64_t target;
    int32_t event_type; // 1=down, 2=dblclick, 3=up, 4=move, 5=scroll, 6=key_down, 7=key_up
    int32_t button;     // 0=left, 1=right, 2=middle, 9=other, -1=none
    uint32_t modifiers; // bit0=shift, bit1=control, bit2=option(Alt), bit3=command(Meta)
    int32_t has_pos;
    double x;
    double y;
    double screen_x;
    double screen_y;
    uint64_t timestamp;
    uint32_t scan_code;
    int32_t angle_dx;
    int32_t angle_dy;
    uint32_t pad;
    const char *key_text;
    const char *device_name;
};
static_assert(sizeof(Qt6InputEventC) == 96, "Qt6InputEventC layout must match Blood Qt6InputEvent");

using VoidCb = void (*)(uint64_t);
using WidgetCb = void (*)(uint64_t, uint64_t);
using WidgetTextCb = void (*)(uint64_t, uint64_t, const char *);
using WidgetBoolCb = void (*)(uint64_t, uint64_t, int32_t);
using WidgetIntCb = void (*)(uint64_t, uint64_t, int32_t);
using TextCb = void (*)(uint64_t, const char *);
using IntCb = void (*)(uint64_t, int32_t);
using ChildBoxCb = void (*)(uint64_t, const char *, int32_t, int32_t, int32_t, int32_t);
using WinActiveCb = void (*)(uint64_t, int32_t);
using InputEventCb = void (*)(uint64_t, const Qt6InputEventC *);
using CanvasEventCb = void (*)(uint64_t, const char *, int32_t, double, double);
using DragStartCb = void (*)(uint64_t, const char *, const char *);
using DragEndCb = void (*)(uint64_t, const char *);
using DropCb = void (*)(uint64_t, const char *, const char *, const char *);

class DonorEventFilter : public QObject {
public:
    QWidget *window;
    WinActiveCb win_cb;
    InputEventCb input_cb;
    uint64_t ctx;

    DonorEventFilter(QWidget *w, WinActiveCb wc, InputEventCb ic, uint64_t c)
        : QObject(w), window(w), win_cb(wc), input_cb(ic), ctx(c) {}

protected:
    bool eventFilter(QObject *target, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (target == window && (t == QEvent::WindowActivate || t == QEvent::WindowDeactivate)) {
            if (win_cb) win_cb(ctx, t == QEvent::WindowActivate ? 1 : 0);
        }

        int32_t kind = 0;
        switch (t) {
            case QEvent::MouseButtonPress: kind = 1; break;
            case QEvent::MouseButtonDblClick: kind = 2; break;
            case QEvent::MouseButtonRelease: kind = 3; break;
            case QEvent::MouseMove: kind = 4; break;
            case QEvent::Wheel: kind = 5; break;
            case QEvent::KeyPress: kind = 6; break;
            case QEvent::KeyRelease: kind = 7; break;
            default: return false;
        }

        auto *widget = qobject_cast<QWidget *>(target);
        if (!widget || !input_cb) return false;

        Qt6InputEventC ev{};
        ev.target = reinterpret_cast<uint64_t>(widget);
        ev.event_type = kind;
        ev.button = -1;

        QByteArray key_utf8;
        QByteArray dev_utf8;

        if (auto *ie = dynamic_cast<QInputEvent *>(e)) {
            ev.modifiers = map_qt_modifiers(ie->modifiers());
            ev.timestamp = static_cast<uint64_t>(ie->timestamp());
            if (const QInputDevice *dev = ie->device()) {
                dev_utf8 = dev->name().toUtf8();
                ev.device_name = dev_utf8.constData();
            }
        }

        if (auto *sp = dynamic_cast<QSinglePointEvent *>(e)) {
            const QPointF p = sp->globalPosition();
            const QPointF at = window->mapFromGlobal(p);
            ev.has_pos = 1;
            ev.x = at.x();
            ev.y = at.y();
            ev.screen_x = p.x();
            ev.screen_y = p.y();
        }

        if (kind == 1 || kind == 2 || kind == 3 || kind == 4) {
            auto *me = static_cast<QMouseEvent *>(e);
            ev.button = map_qt_button(me->button());
        } else if (kind == 5) {
            auto *we = static_cast<QWheelEvent *>(e);
            ev.angle_dx = we->angleDelta().x();
            ev.angle_dy = we->angleDelta().y();
        } else if (kind == 6 || kind == 7) {
            auto *ke = static_cast<QKeyEvent *>(e);
            key_utf8 = ke->text().toUtf8();
            ev.key_text = key_utf8.constData();
            ev.scan_code = static_cast<uint32_t>(ke->nativeScanCode());
        }

        input_cb(ctx, &ev);
        return false;
    }
};

class DonorCanvas : public QWidget {
public:
    CanvasEventCb event_cb;
    uint64_t ctx;

    DonorCanvas(QWidget *parent, CanvasEventCb cb, uint64_t c)
        : QWidget(parent), event_cb(cb), ctx(c) {
        setFocusPolicy(Qt::StrongFocus);
        setAutoFillBackground(true);
    }

protected:
    bool event(QEvent *e) override {
        const char *kind = nullptr;
        switch (e->type()) {
            case QEvent::MouseButtonPress:
            case QEvent::MouseButtonDblClick:
                kind = "down";
                break;
            case QEvent::MouseButtonRelease:
                kind = "up";
                break;
            case QEvent::MouseMove:
                kind = "drag";
                break;
            case QEvent::Wheel:
                kind = "scroll";
                break;
            case QEvent::KeyPress:
                kind = "key_down";
                break;
            case QEvent::KeyRelease:
                kind = "key_up";
                break;
            default:
                return QWidget::event(e);
        }
        int32_t has_pos = 0;
        double lx = 0.0;
        double ly = 0.0;
        if (auto *sp = dynamic_cast<QSinglePointEvent *>(e)) {
            const QPointF at = sp->position();
            has_pos = 1;
            lx = at.x();
            ly = at.y();
        }
        if (event_cb) event_cb(ctx, kind, has_pos, lx, ly);
        e->accept();
        return true;
    }
};

class DonorShelf : public QListWidget {
public:
    DragStartCb drag_start_cb;
    DragEndCb drag_end_cb;
    DropCb drop_cb;
    uint64_t ctx;

    DonorShelf(QWidget *parent, DragStartCb ds, DragEndCb de, DropCb dr, uint64_t c)
        : QListWidget(parent), drag_start_cb(ds), drag_end_cb(de), drop_cb(dr), ctx(c) {
        setDragDropMode(QAbstractItemView::DragDrop);
        setDefaultDropAction(Qt::MoveAction);
    }

protected:
    void startDrag(Qt::DropActions actions) override {
        QByteArray id = objectName().toUtf8();
        QByteArray item = currentItem() ? currentItem()->text().toUtf8() : QByteArray();
        if (drag_start_cb) drag_start_cb(ctx, id.constData(), item.constData());
        QListWidget::startDrag(actions);
        if (drag_end_cb) drag_end_cb(ctx, id.constData());
    }

    void dropEvent(QDropEvent *e) override {
        QByteArray name;
        QByteArray home;
        if (auto *src = qobject_cast<QListWidget *>(e->source())) {
            if (src->currentItem()) name = src->currentItem()->text().toUtf8();
            home = src->objectName().toUtf8();
        }
        QListWidget::dropEvent(e);
        QByteArray self_id = objectName().toUtf8();
        if (drop_cb) drop_cb(ctx, self_id.constData(), name.constData(), home.constData());
    }
};

} // namespace

extern "C" {

void qt6_free_str(uint64_t ptr) {
    if (ptr) std::free(reinterpret_cast<void *>(ptr));
}

uint64_t qt6_app_new() {
    static int argc = 1;
    static char arg0[] = "donor-qt";
    static char *argv[] = {arg0, nullptr};
    auto *app = new QApplication(argc, argv);
    return reinterpret_cast<uint64_t>(app);
}

int32_t qt6_app_exec(uint64_t app_ptr) {
    auto *app = reinterpret_cast<QApplication *>(app_ptr);
    return app ? app->exec() : 1;
}

void qt6_app_connect_focus_changed(uint64_t app_ptr, uint64_t win_ptr, WidgetCb cb, uint64_t ctx) {
    auto *app = reinterpret_cast<QApplication *>(app_ptr);
    auto *win = reinterpret_cast<QWidget *>(win_ptr);
    if (!app || !win || !cb) return;
    QObject::connect(app, &QApplication::focusChanged, win, [win, cb, ctx](QWidget *, QWidget *now) {
        if (now && now->window() == win) {
            cb(ctx, reinterpret_cast<uint64_t>(now));
        }
    });
}

void qt6_app_install_event_filter(uint64_t app_ptr, uint64_t win_ptr, WinActiveCb win_cb, InputEventCb input_cb, uint64_t ctx) {
    auto *app = reinterpret_cast<QApplication *>(app_ptr);
    auto *win = reinterpret_cast<QWidget *>(win_ptr);
    if (!app || !win) return;
    auto *filter = new DonorEventFilter(win, win_cb, input_cb, ctx);
    app->installEventFilter(filter);
}

void qt6_timer_start_repeating(uint64_t parent_ptr, int32_t interval_ms, VoidCb cb, uint64_t ctx) {
    auto *parent = reinterpret_cast<QObject *>(parent_ptr);
    if (!cb) return;
    auto *timer = new QTimer(parent);
    QObject::connect(timer, &QTimer::timeout, [cb, ctx]() { cb(ctx); });
    timer->start(interval_ms);
}

void qt6_timer_single_shot(int32_t interval_ms, VoidCb cb, uint64_t ctx) {
    if (!cb) return;
    QTimer::singleShot(interval_ms, [cb, ctx]() { cb(ctx); });
}

uint64_t qt6_widget_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QWidget(parent));
}

void qt6_widget_set_window_title(uint64_t w_ptr, const char *title) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w && title) w->setWindowTitle(QString::fromUtf8(title));
}

uint64_t qt6_widget_window_title(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    return w ? reinterpret_cast<uint64_t>(dup_qstring(w->windowTitle())) : 0;
}

uint64_t qt6_widget_win_id(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    return w ? static_cast<uint64_t>(w->winId()) : 0;
}

int32_t qt6_widget_is_active_window(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    return (w && w->isActiveWindow()) ? 1 : 0;
}

void qt6_widget_set_geometry(uint64_t w_ptr, int32_t x, int32_t y, int32_t width, int32_t height) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setGeometry(x, y, width, height);
}

void qt6_widget_geometry(uint64_t w_ptr, int32_t *x, int32_t *y, int32_t *width, int32_t *height) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (!w) return;
    const QRect g = w->geometry();
    if (x) *x = g.x();
    if (y) *y = g.y();
    if (width) *width = g.width();
    if (height) *height = g.height();
}

void qt6_widget_set_minimum_size(uint64_t w_ptr, int32_t width, int32_t height) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setMinimumSize(width, height);
}

void qt6_widget_set_maximum_size(uint64_t w_ptr, int32_t width, int32_t height) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setMaximumSize(width, height);
}

void qt6_widget_set_fixed_size(uint64_t w_ptr, int32_t width, int32_t height) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setFixedSize(width, height);
}

void qt6_widget_move(uint64_t w_ptr, int32_t x, int32_t y) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->move(x, y);
}

void qt6_widget_set_show_without_activating(uint64_t w_ptr, int32_t on) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setAttribute(Qt::WA_ShowWithoutActivating, on != 0);
}

void qt6_widget_set_enabled(uint64_t w_ptr, int32_t enabled) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->setEnabled(enabled != 0);
}

void qt6_widget_show(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w) w->show();
}

void qt6_widget_set_object_name(uint64_t w_ptr, const char *name) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w && name) w->setObjectName(QString::fromUtf8(name));
}

uint64_t qt6_widget_object_name(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    return w ? reinterpret_cast<uint64_t>(dup_qstring(w->objectName())) : 0;
}

uint64_t qt6_widget_parent_widget(uint64_t w_ptr) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    return w ? reinterpret_cast<uint64_t>(w->parentWidget()) : 0;
}

void qt6_widget_set_accessible_identifier(uint64_t w_ptr, const char *id) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (!w || !id) return;
#if QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
    w->setAccessibleIdentifier(QString::fromUtf8(id));
#else
    (void)w;
    (void)id;
#endif
}

void qt6_widget_set_accessible_name(uint64_t w_ptr, const char *label) {
    auto *w = reinterpret_cast<QWidget *>(w_ptr);
    if (w && label) w->setAccessibleName(QString::fromUtf8(label));
}

void qt6_window_each_named_child(uint64_t win_ptr, ChildBoxCb cb, uint64_t ctx) {
    auto *win = reinterpret_cast<QWidget *>(win_ptr);
    if (!win || !cb) return;
    const QList<QWidget *> kids = win->findChildren<QWidget *>();
    for (QWidget *c : kids) {
        const QString name = c->objectName();
        if (!name.isEmpty() && c->isVisible() && !name.startsWith(QStringLiteral("qt_"))) {
            const QPoint at = c->mapTo(win, QPoint(0, 0));
            const QByteArray utf8 = name.toUtf8();
            cb(ctx, utf8.constData(), at.x(), at.y(), c->width(), c->height());
        }
    }
}

uint64_t qt6_label_new(const char *text, uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QLabel(text ? QString::fromUtf8(text) : QString(), parent));
}

void qt6_label_set_text(uint64_t lbl_ptr, const char *text) {
    auto *lbl = reinterpret_cast<QLabel *>(lbl_ptr);
    if (lbl && text) lbl->setText(QString::fromUtf8(text));
}

uint64_t qt6_push_button_new(const char *title, uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QPushButton(title ? QString::fromUtf8(title) : QString(), parent));
}

void qt6_button_set_checkable(uint64_t btn_ptr, int32_t checkable) {
    auto *btn = reinterpret_cast<QAbstractButton *>(btn_ptr);
    if (btn) btn->setCheckable(checkable != 0);
}

int32_t qt6_button_is_checked(uint64_t btn_ptr) {
    auto *btn = reinterpret_cast<QAbstractButton *>(btn_ptr);
    return (btn && btn->isChecked()) ? 1 : 0;
}

void qt6_button_set_checked(uint64_t btn_ptr, int32_t checked) {
    auto *btn = reinterpret_cast<QAbstractButton *>(btn_ptr);
    if (btn) btn->setChecked(checked != 0);
}

void qt6_button_connect_clicked(uint64_t btn_ptr, WidgetCb cb, uint64_t ctx) {
    auto *btn = reinterpret_cast<QAbstractButton *>(btn_ptr);
    if (!btn || !cb) return;
    QObject::connect(btn, &QAbstractButton::clicked, [btn_ptr, cb, ctx]() { cb(ctx, btn_ptr); });
}

uint64_t qt6_line_edit_new(const char *text, uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QLineEdit(text ? QString::fromUtf8(text) : QString(), parent));
}

uint64_t qt6_line_edit_text(uint64_t le_ptr) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    return le ? reinterpret_cast<uint64_t>(dup_qstring(le->text())) : 0;
}

void qt6_line_edit_set_password_mode(uint64_t le_ptr) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (le) le->setEchoMode(QLineEdit::Password);
}

void qt6_line_edit_set_int_validator(uint64_t le_ptr, int32_t bottom, int32_t top) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (le) le->setValidator(new QIntValidator(bottom, top, le));
}

void qt6_line_edit_set_input_mask(uint64_t le_ptr, const char *mask) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (le && mask) le->setInputMask(QString::fromUtf8(mask));
}

void qt6_line_edit_set_read_only(uint64_t le_ptr, int32_t ro) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (le) le->setReadOnly(ro != 0);
}

void qt6_line_edit_connect_text_edited(uint64_t le_ptr, WidgetTextCb cb, uint64_t ctx) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (!le || !cb) return;
    QObject::connect(le, &QLineEdit::textEdited, [le_ptr, cb, ctx](const QString &now) {
        const QByteArray utf8 = now.toUtf8();
        cb(ctx, le_ptr, utf8.constData());
    });
}

void qt6_line_edit_connect_editing_finished(uint64_t le_ptr, WidgetCb cb, uint64_t ctx) {
    auto *le = reinterpret_cast<QLineEdit *>(le_ptr);
    if (!le || !cb) return;
    QObject::connect(le, &QLineEdit::editingFinished, [le_ptr, cb, ctx]() { cb(ctx, le_ptr); });
}

uint64_t qt6_plain_text_edit_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QPlainTextEdit(parent));
}

uint64_t qt6_plain_text_edit_to_plain_text(uint64_t pte_ptr) {
    auto *pte = reinterpret_cast<QPlainTextEdit *>(pte_ptr);
    return pte ? reinterpret_cast<uint64_t>(dup_qstring(pte->toPlainText())) : 0;
}

uint64_t qt6_check_box_new(const char *title, uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QCheckBox(title ? QString::fromUtf8(title) : QString(), parent));
}

void qt6_check_box_connect_toggled(uint64_t cb_ptr, WidgetBoolCb cb, uint64_t ctx) {
    auto *box = reinterpret_cast<QCheckBox *>(cb_ptr);
    if (!box || !cb) return;
    QObject::connect(box, &QCheckBox::toggled, [cb_ptr, cb, ctx](bool on) {
        cb(ctx, cb_ptr, on ? 1 : 0);
    });
}

uint64_t qt6_radio_button_new(const char *title, uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QRadioButton(title ? QString::fromUtf8(title) : QString(), parent));
}

uint64_t qt6_button_group_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QObject *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QButtonGroup(parent));
}

void qt6_button_group_add_button(uint64_t grp_ptr, uint64_t btn_ptr) {
    auto *grp = reinterpret_cast<QButtonGroup *>(grp_ptr);
    auto *btn = reinterpret_cast<QAbstractButton *>(btn_ptr);
    if (grp && btn) grp->addButton(btn);
}

void qt6_button_group_connect_clicked(uint64_t grp_ptr, TextCb cb, uint64_t ctx) {
    auto *grp = reinterpret_cast<QButtonGroup *>(grp_ptr);
    if (!grp || !cb) return;
    QObject::connect(grp, &QButtonGroup::buttonClicked, [cb, ctx](QAbstractButton *b) {
        if (!b) return;
        const QByteArray utf8 = b->text().toUtf8();
        cb(ctx, utf8.constData());
    });
}

uint64_t qt6_combo_box_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QComboBox(parent));
}

void qt6_combo_box_add_item(uint64_t combo_ptr, const char *text) {
    auto *combo = reinterpret_cast<QComboBox *>(combo_ptr);
    if (combo && text) combo->addItem(QString::fromUtf8(text));
}

uint64_t qt6_combo_box_current_text(uint64_t combo_ptr) {
    auto *combo = reinterpret_cast<QComboBox *>(combo_ptr);
    return combo ? reinterpret_cast<uint64_t>(dup_qstring(combo->currentText())) : 0;
}

void qt6_combo_box_connect_text_changed(uint64_t combo_ptr, TextCb cb, uint64_t ctx) {
    auto *combo = reinterpret_cast<QComboBox *>(combo_ptr);
    if (!combo || !cb) return;
    QObject::connect(combo, &QComboBox::currentTextChanged, [cb, ctx](const QString &t) {
        const QByteArray utf8 = t.toUtf8();
        cb(ctx, utf8.constData());
    });
}

uint64_t qt6_slider_new_horizontal(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QSlider(Qt::Horizontal, parent));
}

void qt6_slider_set_range(uint64_t slider_ptr, int32_t lo, int32_t hi) {
    auto *s = reinterpret_cast<QSlider *>(slider_ptr);
    if (s) s->setRange(lo, hi);
}

void qt6_slider_set_value(uint64_t slider_ptr, int32_t v) {
    auto *s = reinterpret_cast<QSlider *>(slider_ptr);
    if (s) s->setValue(v);
}

int32_t qt6_slider_value(uint64_t slider_ptr) {
    auto *s = reinterpret_cast<QSlider *>(slider_ptr);
    return s ? s->value() : 0;
}

void qt6_slider_connect_value_changed(uint64_t slider_ptr, IntCb cb, uint64_t ctx) {
    auto *s = reinterpret_cast<QSlider *>(slider_ptr);
    if (!s || !cb) return;
    QObject::connect(s, &QSlider::valueChanged, [cb, ctx](int v) { cb(ctx, v); });
}

uint64_t qt6_spin_box_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QSpinBox(parent));
}

void qt6_spin_box_set_range(uint64_t spin_ptr, int32_t lo, int32_t hi) {
    auto *s = reinterpret_cast<QSpinBox *>(spin_ptr);
    if (s) s->setRange(lo, hi);
}

void qt6_spin_box_set_value(uint64_t spin_ptr, int32_t v) {
    auto *s = reinterpret_cast<QSpinBox *>(spin_ptr);
    if (s) s->setValue(v);
}

int32_t qt6_spin_box_value(uint64_t spin_ptr) {
    auto *s = reinterpret_cast<QSpinBox *>(spin_ptr);
    return s ? s->value() : 0;
}

uint64_t qt6_scroll_area_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QScrollArea(parent));
}

void qt6_scroll_area_set_widget(uint64_t area_ptr, uint64_t inside_ptr) {
    auto *area = reinterpret_cast<QScrollArea *>(area_ptr);
    auto *inside = reinterpret_cast<QWidget *>(inside_ptr);
    if (area && inside) area->setWidget(inside);
}

void qt6_scroll_area_connect_vscroll(uint64_t area_ptr, WidgetIntCb cb, uint64_t ctx) {
    auto *area = reinterpret_cast<QAbstractScrollArea *>(area_ptr);
    if (!area || !cb || !area->verticalScrollBar()) return;
    QObject::connect(area->verticalScrollBar(), &QScrollBar::valueChanged, [area_ptr, cb, ctx](int v) {
        cb(ctx, area_ptr, v);
    });
}

uint64_t qt6_list_widget_new(uint64_t parent_ptr) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new QListWidget(parent));
}

void qt6_list_widget_add_item(uint64_t lw_ptr, const char *text) {
    auto *lw = reinterpret_cast<QListWidget *>(lw_ptr);
    if (lw && text) lw->addItem(QString::fromUtf8(text));
}

void qt6_list_widget_set_scroll_per_item(uint64_t lw_ptr) {
    auto *lw = reinterpret_cast<QListWidget *>(lw_ptr);
    if (lw) lw->setVerticalScrollMode(QAbstractItemView::ScrollPerItem);
}

int32_t qt6_list_widget_count(uint64_t lw_ptr) {
    auto *lw = reinterpret_cast<QListWidget *>(lw_ptr);
    return lw ? lw->count() : 0;
}

uint64_t qt6_list_widget_item_text(uint64_t lw_ptr, int32_t index) {
    auto *lw = reinterpret_cast<QListWidget *>(lw_ptr);
    if (!lw) return 0;
    QListWidgetItem *item = lw->item(index);
    return item ? reinterpret_cast<uint64_t>(dup_qstring(item->text())) : 0;
}

uint64_t qt6_canvas_new(uint64_t parent_ptr, CanvasEventCb event_cb, uint64_t ctx) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new DonorCanvas(parent, event_cb, ctx));
}

uint64_t qt6_shelf_new(uint64_t parent_ptr, DragStartCb drag_start_cb, DragEndCb drag_end_cb, DropCb drop_cb, uint64_t ctx) {
    auto *parent = reinterpret_cast<QWidget *>(parent_ptr);
    return reinterpret_cast<uint64_t>(new DonorShelf(parent, drag_start_cb, drag_end_cb, drop_cb, ctx));
}

} // extern "C"
