const _getStatusPage = async (workspaceId, fetch) => {
	return fetch
		.request(`ws/${workspaceId}/status-pages`)
		.then(({ status_pages }) => status_pages?.[0]?.id)
		.catch(() => {
			return false;
		});
};

const _getServiceComponents = async (statusPageId, fetch) => {
	return fetch
		.request(`status/pages/${statusPageId}/service-components`)
		.then(({ service_components }) => service_components)
		.catch(() => {
			return false;
		});
};

const _isServiceAssociatedWithStatusPage = (serviceID, serviceComponents) => {
	return serviceComponents.some((serviceComponent) => {
		let isServiceAssociated =
			serviceComponent.settings?.external_display_id == serviceID;
		let isServiceAssociatedWithChildren = function () {
			return (
				serviceComponent.components?.length > 0 &&
				_isServiceAssociatedWithStatusPage(
					serviceID,
					serviceComponent.components
				)
			);
		};
		return isServiceAssociated || isServiceAssociatedWithChildren();
	});
};

const isStatusPageComponentAssociated = async (
	workspaceID,
	serviceId,
	fetch,
	isStatuePageFeatureEnabled
) => {
	if(!isStatuePageFeatureEnabled) return false;
	let statusPageId = await _getStatusPage(workspaceID, fetch);
    if (statusPageId) {
        let serviceComponents = await _getServiceComponents(statusPageId, fetch);
        if (serviceComponents) {
            return await _isServiceAssociatedWithStatusPage(
                serviceId,
                serviceComponents
            );
        }
    }
    return false;
};

export {
    isStatusPageComponentAssociated
}