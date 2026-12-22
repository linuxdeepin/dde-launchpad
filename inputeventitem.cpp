// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later
#include "inputeventitem.h"
#include <QCoreApplication>
#include <QGuiApplication>
#include <QInputMethodQueryEvent>
#include <QKeyEvent>
#include <QLoggingCategory>
#include <QQuickWindow>
#include <QTimer>
#if __has_include(<xcb/xcb.h>)
#include <xcb/xcb.h>
#define LAUNCHPAD_HAS_XCB_HEADER 1
#endif
namespace {
Q_LOGGING_CATEGORY(logInputEvent, "org.deepin.dde.launchpad.input")
constexpr qint64 kImKeyReplyWindowMs = 300;
}

InputEventItem::InputEventItem()
{
    if (qApp) {
        qApp->installEventFilter(this);
        qApp->installNativeEventFilter(this);
    }
}

InputEventItem::~InputEventItem()
{
    if (qApp) {
        qApp->removeEventFilter(this);
        qApp->removeNativeEventFilter(this);
    }
}

QQuickItem* InputEventItem::inputMethodSource() const
{
    return m_inputMethodSource;
}

void InputEventItem::setInputMethodSource(QQuickItem* source)
{
    if (m_inputMethodSource != source) {
        m_inputMethodSource = source;
        Q_EMIT inputMethodSourceChanged();
    }
}

void InputEventItem::resetNativeKeyTracking()
{
    m_nativeKeyPending = false;
    m_sawKeyEvent = false;
    m_nativeKeyTimer.invalidate();
}

void InputEventItem::focusInputMethodSourceIfNeeded()
{
    if (!m_inputMethodSource || m_inputMethodSource->hasActiveFocus() || !m_inputMethodSource->isVisible())
        return;

    QQuickWindow *win = window();
    if (!win || !win->isActive())
        return;

    QQuickItem *focusItem = win->activeFocusItem();
    if (focusItem != this && !this->children().contains(focusItem))
        return;

    qCDebug(logInputEvent) << "Focusing inputMethodSource on IME composition start";
    m_inputMethodSource->forceActiveFocus();
}

bool InputEventItem::nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result)
{
    Q_UNUSED(result)
#ifdef LAUNCHPAD_HAS_XCB_HEADER
    if (eventType == "xcb_generic_event_t" && message && m_inputMethodSource
        && !m_inputMethodSource->hasActiveFocus()) {
        auto *ev = static_cast<xcb_generic_event_t *>(message);
        const uint8_t responseType = ev->response_type & ~0x80;
        if (responseType == XCB_KEY_PRESS) {
            auto *keyPress = reinterpret_cast<xcb_key_press_event_t *>(ev);
            QQuickWindow *win = window();
            if (win && win->isActive()
                && keyPress->event == static_cast<xcb_window_t>(win->winId())) {
                QQuickItem *focusItem = win->activeFocusItem();
                const bool baseFocused = (focusItem == this || this->children().contains(focusItem));
                const uint16_t shortcutMods = XCB_MOD_MASK_CONTROL | XCB_MOD_MASK_1 | XCB_MOD_MASK_4;
                if (baseFocused && !(keyPress->state & shortcutMods)) {
                    m_nativeKeyPending = true;
                    m_sawKeyEvent = false;
                    m_nativeKeyTimer.restart();
                } else {
                    resetNativeKeyTracking();
                }
            }
        }
    }
#else
    Q_UNUSED(eventType)
    Q_UNUSED(message)
#endif
    return false;
}

QVariant InputEventItem::inputMethodQuery(Qt::InputMethodQuery query) const
{
    if (m_inputMethodSource) {
        if (query == Qt::ImCursorRectangle) {
            QVariant result = m_inputMethodSource->inputMethodQuery(query);
            QRectF rect = result.toRectF();
            QPointF mapped = m_inputMethodSource->mapToItem(this, rect.topLeft());
            rect.moveTopLeft(mapped);
            return rect;
        }
    }
    return QQuickItem::inputMethodQuery(query);
}

bool InputEventItem::eventFilter(QObject *obj, QEvent *event) {
    switch (event->type()) {
    case QEvent::FocusIn:
    case QEvent::FocusOut:
    case QEvent::WindowActivate:
    case QEvent::WindowDeactivate:
    case QEvent::Show:
    case QEvent::Hide:
        if (window() && (obj == window() || obj == this || this->children().contains(obj))) {
            resetNativeKeyTracking();
        }
        return QObject::eventFilter(obj, event);
    case QEvent::KeyPress:
    case QEvent::KeyRelease:
        if (m_nativeKeyPending && window()
            && (obj == window() || obj == this || this->children().contains(obj))) {
            m_sawKeyEvent = true;
            m_nativeKeyPending = false;
        }
        return QObject::eventFilter(obj, event);
    default:
        break;
    }

    if (event->type() == QEvent::InputMethodQuery && m_inputMethodSource
        && obj != m_inputMethodSource && (obj == this || this->children().contains(obj))) {
        auto *queryEvent = static_cast<QInputMethodQueryEvent *>(event);
        if (queryEvent->queries().testFlag(Qt::ImCursorRectangle)) {
            if (m_nativeKeyPending && !m_focusCheckPending && !m_inputMethodSource->hasActiveFocus()
                && m_nativeKeyTimer.isValid() && m_nativeKeyTimer.elapsed() < kImKeyReplyWindowMs) {
                m_focusCheckPending = true;
                QTimer::singleShot(0, this, [this]() {
                    m_focusCheckPending = false;
                    if (!m_sawKeyEvent && m_nativeKeyPending
                        && m_nativeKeyTimer.isValid() && m_nativeKeyTimer.elapsed() < kImKeyReplyWindowMs) {
                        resetNativeKeyTracking();
                        focusInputMethodSourceIfNeeded();
                    }
                });
            }
            if (this->children().contains(obj)) {
                if (auto *targetItem = qobject_cast<QQuickItem *>(obj)) {
                    const Qt::InputMethodQueries otherQueries = queryEvent->queries() & ~Qt::ImCursorRectangle;
                    if (otherQueries) {
                        QInputMethodQueryEvent otherEvent(otherQueries);
                        QCoreApplication::sendEvent(targetItem, &otherEvent);
                        for (uint i = 0; i < 32; ++i) {
                            const auto q = static_cast<Qt::InputMethodQuery>(1u << i);
                            if (otherQueries.testFlag(q)) {
                                queryEvent->setValue(q, otherEvent.value(q));
                            }
                        }
                    }
                    QVariant result = m_inputMethodSource->inputMethodQuery(Qt::ImCursorRectangle);
                    QRectF rect = result.toRectF();
                    QPointF mapped = m_inputMethodSource->mapToItem(targetItem, rect.topLeft());
                    rect.moveTopLeft(mapped);
                    queryEvent->setValue(Qt::ImCursorRectangle, rect);
                    queryEvent->accept();
                    return true;
                }
            }
        }
    }

    if (event->type() == QEvent::InputMethod && (this->children().contains(obj) || obj == this)) {
        resetNativeKeyTracking();
        QInputMethodEvent *inputMethodEvent = static_cast<QInputMethodEvent *>(event);
        qCDebug(logInputEvent) << "Input method event received:" << inputMethodEvent->commitString();
        if (!inputMethodEvent->commitString().isEmpty()) {
            qCInfo(logInputEvent) << "Emitting input received signal:" << inputMethodEvent->commitString();
            Q_EMIT inputReceived(inputMethodEvent->commitString());
        } else if (!inputMethodEvent->preeditString().isEmpty() && m_inputMethodSource
                   && !m_inputMethodSource->hasActiveFocus()) {
            focusInputMethodSourceIfNeeded();
            if (m_inputMethodSource && m_inputMethodSource->hasActiveFocus()) {
                QCoreApplication::sendEvent(m_inputMethodSource, inputMethodEvent);
                return true;
            }
        }
    }
    return QObject::eventFilter(obj, event);
}
