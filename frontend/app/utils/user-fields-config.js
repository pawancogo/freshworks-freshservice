import { getLanguageNameByCode } from "./common";

/**
 * Utility functions for user fields configuration
 */

/**
 * Creates the configuration array for user fields display
 * @param {Object} params - The parameters object
 * @param {Object} params.user - The user object containing field values
 * @param {Object} params.reportingManager - The reporting manager object
 * @param {Object} params.intl - The internationalization service
 * @param {boolean} [params.isMSPEnabled=false] - When true, department-related labels use MSP translation keys
 * @returns {Array} Array of field configuration objects
 */
export function getUserFieldsConfig({ user, reportingManager, intl, isMSPEnabled = false }) {
	const secondaryEmails = user.secondaryEmails ? user.secondaryEmails.split(', ') : [];
	
	return [
		{
			key: 'email',
			label: intl.t('fs.common.user_fields.email'),
			value: user.email,
			class: 'ellipsis',
		},
		{
			key: 'first_name',
			label: intl.t('fs.common.user_fields.first_name'),
			value: user.firstName,
			class: 'ellipsis',
		},
		{
			key: 'last_name',
			label: intl.t('fs.common.user_fields.last_name'),
			value: user.lastName,
			class: 'ellipsis',
		},
		{
			key: 'job_title',
			label: intl.t('fs.common.title'),
			value: user.jobTitle,
			class: 'ellipsis',
		},
		{
			key: 'work_phone',
			label: intl.t('fs.common.user_fields.work_phone'),
			value: user.workPhoneNumber,
			class: 'ellipsis',
		},
		{
			key: 'mobile_phone',
			label: intl.t('fs.common.user_fields.mobile_phone'),
			value: user.mobilePhoneNumber,
			class: 'ellipsis',
		},
		{
			key: 'time_zone',
			label: intl.t('fs.assets.relationship_map.details_modal.time_zone'),
			value: user.timeZone,
			class: 'ellipsis',
		},
		{
			key: 'language',
			label: intl.t('fs.service_request.manage_translation.language'),
			value: getLanguageNameByCode(user.language),
			class: 'ellipsis',
		},
		{
			key: 'secondary_emails',
			label: intl.t('fs.clients.contact.secondary_emails'),
			value: secondaryEmails,
			truncatedValue: secondaryEmails.slice(0, 2),
			class: 'ellipsis',
		},
		{
			key: 'departments',
			label: intl.t(isMSPEnabled ? 'fs.common.department_msp' : 'fs.common.department'),
			value: user.departments,
			truncatedValue: user.departments ? user.departments.slice(0, 3) : [],
			class: 'ellipsis',
		},
		{
			key: 'can_see_all_tickets_from_this_department',
			label: intl.t(
				isMSPEnabled ? 'fs.clients.contact.can_see_all_tickets_from_this_department_msp' : 'fs.clients.contact.can_see_all_tickets_from_this_department'
			),
			value: user.departmentHead && intl.t('fs.common.yes'),
			class: 'ellipsis',
		},
		{
			key: 'can_see_all_changes_from_this_department',
			label: intl.t(
				isMSPEnabled ? 'fs.tickets.requester_view.can_see_all_changes_from_this_department_msp' : 'fs.tickets.requester_view.can_see_all_changes_from_this_department'
			),
			value: user.changeDepartmentHead && intl.t('fs.common.yes'),
			class: 'ellipsis',
		},
		{
			key: 'location',
			label: intl.t('fs.common.location'),
			value: user.location?.locationPath,
			class: 'ellipsis',
		},
		{
			key: 'time_format',
			label: intl.t('fs.clients.contact.time_format'),
			value: user.timeFormat,
			class: 'ellipsis',
		},
		{
			key: 'address',
			label: intl.t('fs.clients.contact.address'),
			value: user.address,
			class: 'ellipsis-clamp-2 break-word',
		},
		{
			key: 'reporting_manager',
			label: intl.t('fs.common.reporting_manager'),
			value: reportingManager,
			class: 'ellipsis',
		},
		{
			key: 'background_information',
			label: intl.t('fs.clients.contact.background_information'),
			value: user.description,
			class: 'ellipsis-clamp-2 break-word',
		},
	];
}
