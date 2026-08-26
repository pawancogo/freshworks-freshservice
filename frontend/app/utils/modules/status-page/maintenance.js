
import { A } from '@ember/array';
import { MAINTENANCE_REMINDERS_ENUMS, MAINTENANCE_REMINDERS_DURATION_MAP, MAINTENANCE_REMINDERS } from 'freshservice/constants/admin/status-page/maintenance';

/**
 * Getting all the impacted services from all the pages
 * @param {Number} page : To get the impacted services on each page
 * @param {Model} maintenanceWindow 
 * @param {A([])} associatedImpactedServices : All associated impacted service
 * @returns 
 */
const getAllMaintenanceWindowAssociatedImpactedServices = async (maintenanceWindow, associatedImpactedServices = A([]), page = 1) => {
    const impactedServicesWithMetaData = await maintenanceWindow.getImpactedServices({
        page
    });
    const impactedServices = impactedServicesWithMetaData.impacted_services
    const metaData = impactedServicesWithMetaData?.meta
    if (associatedImpactedServices.length) {
        associatedImpactedServices.push(...impactedServices);
    } else {
        associatedImpactedServices = impactedServices;
    }

    if (metaData.current_page < metaData.total_pages) {
        await getAllMaintenanceWindowAssociatedImpactedServices(maintenanceWindow, associatedImpactedServices, metaData.current_page + 1);
    }
    return associatedImpactedServices;
}

/**
 * Gets all the asscoiated impacted services for given change
 * @param {Ember Model} change 
 * @param {A([])} associatedImpactedServices 
 */
const getChangeImpactedServices = async (change) => {
    const impactedServicesResponse = await change.fetchAssociatedImpactedServices();
    let associatedImpactedservices = impactedServicesResponse?.associated_impacted_services || [];
    if (associatedImpactedservices?.length) {
        associatedImpactedservices = associatedImpactedservices.map(
            (serviceObj) => serviceObj.service
        );
    }
    return associatedImpactedservices;
}

const getAllAssociatedImpactedServices = async (model, isChangeModel) => {
    return isChangeModel ? getChangeImpactedServices(model) : getAllMaintenanceWindowAssociatedImpactedServices(model);
}

//TODO:ITOM:SM: Rewrite setNotificationOptions it in better way 
/**
 * Setting reminders to status-maintenance model
 * @param {Model} statusMaintenance :status-maintenance model
 */
const setNotificationOptions = (statusMaintenance) =>  {
    const selectedNotifications = [];
    statusMaintenance.notifications.forEach(notification => {
        const { trigger, options } = notification;
        if (trigger === MAINTENANCE_REMINDERS_ENUMS.BEFORE) {
            let selectedNotification = options?.value === MAINTENANCE_REMINDERS_DURATION_MAP.ONE_HOUR ? MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR : MAINTENANCE_REMINDERS.BEFORE_ONE_DAY
            selectedNotifications.push(selectedNotification);
        } else if (trigger === MAINTENANCE_REMINDERS_ENUMS.ON_START) {
            selectedNotifications.push(MAINTENANCE_REMINDERS.ON_START);
        } else if (trigger === MAINTENANCE_REMINDERS_ENUMS.ON_COMPLETE) {
            selectedNotifications.push(MAINTENANCE_REMINDERS.ON_COMPLETE);
        }
    });
    return selectedNotifications;
}
export {
    getAllAssociatedImpactedServices,
    setNotificationOptions
}