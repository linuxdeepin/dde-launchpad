// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef INPUTEVENTITEM_H
#define INPUTEVENTITEM_H

#include <QAbstractNativeEventFilter>
#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQuickItem>

class InputEventItem : public QQuickItem, public QAbstractNativeEventFilter
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickItem* inputMethodSource READ inputMethodSource WRITE setInputMethodSource NOTIFY inputMethodSourceChanged)
public:
    InputEventItem();
    ~InputEventItem() override;

    QQuickItem* inputMethodSource() const;
    void setInputMethodSource(QQuickItem* source);

    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;

protected:
    bool eventFilter(QObject *obj, QEvent *event) override;
    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result) override;

signals:
    void inputReceived(const QString &input);
    void inputMethodSourceChanged();

private:
    void focusInputMethodSourceIfNeeded();
    void resetNativeKeyTracking();

    QPointer<QQuickItem> m_inputMethodSource;
    QElapsedTimer m_nativeKeyTimer;
    bool m_nativeKeyPending = false;
    bool m_sawKeyEvent = false;
    bool m_focusCheckPending = false;
};

#endif // INPUTEVENTITEM_H
