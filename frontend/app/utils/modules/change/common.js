import { CHANGE_MATCHING_WINDOW_PAYLOAD } from "freshservice/constants/changes/new-change";
import { CHANGE_MATCHING_WINDOW_DETAILS_PAYLOAD } from "freshservice/constants/changes/change-property";

const getChangeMatchingWindows = async ({ model, currentAccount, fetchService, handleFormSubmitFailure, isDetailsPage = false, associatedAssets, formFieldHash }) => {
	let maintenanceWindows, matchingWindows = [];
	let hasMatchingWindow = false;
	let changePayload = isDetailsPage ? CHANGE_MATCHING_WINDOW_DETAILS_PAYLOAD(model) : CHANGE_MATCHING_WINDOW_PAYLOAD(model, currentAccount.id, associatedAssets, formFieldHash, currentAccount.isD42Enabled);

	if(currentAccount.isMultiWorkspaceMode) {
		changePayload['workspace_id'] = model.workspaceId || '';
	}

	const { change_windows } = await fetchService.request('change_windows/matching_windows', {
		method: 'POST',
		body: {
			itil_change: changePayload,
			type: "maintenance_events",
			source: "ember"
		}
	}).catch((errorResponse) => {
		handleFormSubmitFailure(errorResponse, 'FETCH_SERVICE_CALL')
		return [];
	});

	maintenanceWindows = change_windows;

	if (maintenanceWindows?.length) {
		maintenanceWindows.forEach((item) => {
			const isItemMatching = (item.id === model.changeWindowId);
			
			if(item.show_window && isItemMatching) {
				hasMatchingWindow = true;
			}
			
			if(item.show_window || isItemMatching) {
				matchingWindows.push(item);
			}
		});
	}

	return {
		maintenanceWindows,
		matchingWindows,
		hasMatchingWindow
	}
}

export {
	getChangeMatchingWindows
}