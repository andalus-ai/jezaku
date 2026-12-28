package tech.kayys.jezaku.notifications;

import tech.kayys.jezaku.notifications.NotificationDtos.NotificationPreferences;

import java.util.List;

interface NotificationRepository {
    void saveNotification(NotificationRecord notification);

    NotificationRecord findNotificationById(String notificationId);

    List<NotificationRecord> findAllNotifications();

    /** One user's notifications, in no particular order. */
    List<NotificationRecord> findNotificationsByUserId(String userId);

    /** The notification created for one messaging fan-out delivery, or null. */
    NotificationRecord findNotificationBySourceDelivery(String source, String deliveryId);

    boolean deleteNotificationById(String notificationId);

    void saveDevice(DeviceRecord device);

    DeviceRecord findDeviceById(String deviceId);

    List<DeviceRecord> findAllDevices();

    List<DeviceRecord> findDevicesByUserId(String userId);

    void savePreferences(String userId, NotificationPreferences preferences);

    NotificationPreferences findPreferencesByUserId(String userId);

    void saveDeliveryEvent(NotificationDeliveryEvent event);

    List<NotificationDeliveryEvent> findDeliveryEventsByNotificationId(String notificationId);
}
