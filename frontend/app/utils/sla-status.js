import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import TimeUtil from 'freshservice/utils/time-util';

//slaStatus: computation logic handled here for ticket module

const getDueInfo = (model, intl, moment) => {
	let dueByStatus = moment.moment().isAfter(moment.moment(model.dueBy)) ? 'already_overdue' : 'due_in';
	return intl.t(`fs.tickets.sla_status.${dueByStatus}`, {
			time_words: TimeUtil.getRelativeDateFromNow(
				model.dueBy,
				moment,
				true
			),
		});
}

const getOnHoldOrClosedStatusInfo = (model, intl, moment) => {
	let dateValue = getStatusChangedGetter(model);
	if (dateValue) {
		return intl.t('fs.tickets.sla_status.state_for_duration', {
			state: model.statusName,
			time_words: TimeUtil.getRelativeDateFromNow(
				new Date(dateValue),
				moment,
				true
			),
		});
	} else {
		return model.statusName;
	}
}

const isEntityResolvedEarlier = (model, moment) => {
	let modelName = model?.constructor?.modelName;
	let entityResolvedAt = (['change','problem'].includes(modelName)) ? getClosedAt(model) : getResolvedAt(model);
	return moment.moment(entityResolvedAt).isBefore(moment.moment(model.dueBy));
}

const getResolvedAt = (model) => {
	return getUpdatedValue(model, 'resolved_at');
}

const getClosedAt = (model) => {
	return getUpdatedValue(model, 'closed_at');
}

const getUpdatedValue = (model, attr) => {
	return model.stats[attr];
}

const getStatusUpdatedAt = (model) => {
	return model.stats.status_updated_at;
}

const getPendingSince = (model) => {
	return model.stats.pending_since;
}

const getStatusChangedGetter = (model) => {
	const stateHash = {
		[TICKET_STATUS_KEY_BY_VALUE.RESOLVED]: getResolvedAt(model),
		[TICKET_STATUS_KEY_BY_VALUE.PENDING]: getPendingSince(model),
		[TICKET_STATUS_KEY_BY_VALUE.CLOSED]: getClosedAt(model)
	};

	return stateHash[model.status] || getStatusUpdatedAt(model);
}

const isTicketClosable = (model, onholdAndClosedStatus) => {
	return !(
		onholdAndClosedStatus.includes(+model.status) ||
		model.deleted
	);
}

const getSlaStatus = (model, onholdAndClosedStatus, intl, moment) => {
	if (model.isActive) {
		return isTicketClosable(model, onholdAndClosedStatus)
			? getDueInfo(model, intl, moment)
			: getOnHoldOrClosedStatusInfo(model, intl, moment);
	} else {
		return isEntityResolvedEarlier(model, moment)
			? intl.t('fs.tickets.sla_status.resolved_on_time')
			: intl.t('fs.tickets.sla_status.resolved_late');
	}
}

const calculateDueByDateMenuPosition = (trigger, isRTL, scopeSelector) => {
	const scopePrefix = scopeSelector ? `${scopeSelector} ` : '';
	let datePickerDropdownContent = document.querySelector(`${scopePrefix}.dropdown-datepicker`);

		// DateMenuPicker content is Open
		if (datePickerDropdownContent) {

			let datePickerTrigger = document.querySelector('.date-menu-picker-trigger');
			let { top } = datePickerTrigger.getBoundingClientRect();

			// Trigger is passing from Basic dropdown
			const TRIGGER_CONTENT_SPACE = 40; // Space between trigger and content
			const PAGE_CONTENT_SPACE = 206; // Space between nearer PAGE (left or right) side and content

			if (trigger) {
				let style = (isRTL)
					? { top: top + TRIGGER_CONTENT_SPACE, left: PAGE_CONTENT_SPACE }
					: { top: top + TRIGGER_CONTENT_SPACE, right: PAGE_CONTENT_SPACE };
				return { style };
			} else {
				// Main page scrolls, sticky element sidebar changes
				datePickerDropdownContent.style.setProperty('top', `${top + TRIGGER_CONTENT_SPACE}px`);
				if(isRTL) {
					datePickerDropdownContent.style.setProperty('left', `${PAGE_CONTENT_SPACE}px`);
				} else {
					datePickerDropdownContent.style.setProperty('right', `${PAGE_CONTENT_SPACE}px`);
				}
			}
		}
}

export {
	isEntityResolvedEarlier,
	getSlaStatus,
	calculateDueByDateMenuPosition
};
