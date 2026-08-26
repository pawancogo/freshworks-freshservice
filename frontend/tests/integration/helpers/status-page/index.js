import { click } from '@ember/test-helpers';
import { selectChoose, typeInSearch } from 'ember-power-select/test-support/helpers';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { STATUS_PAGES_URLS } from 'freshservice/constants/app-components/status-page';

const getStatusPageWithComponents = async (context) => {
	const store = context.owner.lookup('service:store');

	// Create a status page
	context.server.create('status-page', 'withComponents');
	
	
	const model = await store.findAll('status-page');
	const statusPageObject = model.firstObject;
	await statusPageObject.components;
	return statusPageObject;
};

const getStatusServices = (components) => {
	return components.reduce((acc, component) => {
		if (component.typeId === COMPONENT_TYPES.SERVICE) {
			acc.push(component);
		} else {
			let statusServices = getStatusServices(component.components);
			acc.push(...statusServices);
		}
		return acc;
	}, []);
};

const addGetServiceEndpoint = async (context) => {
	context.server.get('/api/_/services/:id', (schema, request) => {
		const { id } = request.params;
		return schema.services.findBy({
			display_id: id,
		});
	});
};

/**
 * Mapping the services to their group.
 */
const getServicesByGroups = (impactedServices) => {
    const groupedServices = [];

    impactedServices?.forEach((service) => {
        const groupName = service.fullParentName;
        const existingGroupIndex = groupedServices.findIndex(
            (group) => group.groupName === groupName
        );
        if (existingGroupIndex !== -1) {
            groupedServices[existingGroupIndex].services.push(service);
        } else {
            groupedServices.push({
                groupName,
                services: [service],
            });
        }
    });

    return groupedServices;
};

/**
 * Resolves the service settings URL by substituting workspaceId and statusPageId
 * into the STATUS_PAGES_URLS.SERVICE_SETTINGS template, mirroring what the
 * configureStatusServicesLinkAttributes getter does in the component.
 */
const buildServiceSettingsUrl = (workspaceId, statusPageId) => {
	return STATUS_PAGES_URLS.SERVICE_SETTINGS
		.replace(':workspaceId', workspaceId)
		.replace(':statusPageId', statusPageId);
};

/**
 * NBSP/U+202F before AM/PM can break `\s`; collapse so regex matchers stay stable.
 */
const normalizeAmpmTimeLabel = (raw) => {
	return String(raw ?? '')
		.replace(/\u202f/g, ' ')
		.replace(/\u00a0/g, ' ')
		.replace(/\s+/g, ' ')
		.trim();
};

/**
 * Open a time Ember Power Select and either choose an option or type a value (then optionally click to blur).
 *
 * @param {string} timeScope - Selector for the field’s time basic-dropdown trigger, e.g.
 *   `` `${field.scope} ${field.time.scope}` `` from a page object.
 * @param {string} time - Option label when `mode` is `choose`, or typed value when `mode` is `search`.
 * @param {{ mode?: 'choose' | 'search', confirmSelector?: string }} [options]
 *   Pass `confirmSelector` to blur after picking or typing (runs for both `choose` and `search`).
 */
async function selectTime(
	timeScope,
	time,
	{ mode = 'choose', confirmSelector } = {}
) {
	await basicDropdownClickTrigger(timeScope);
	if (mode === 'choose') {
		await selectChoose(timeScope, time);
	} else {
		await typeInSearch(timeScope, time);
	}
	if (confirmSelector) {
		await click(confirmSelector);
	}
}

/**
 * Wall-clock HH:mm in `timeZone` for stable assertions (e.g. 24h picker labels).
 * Uses sv-SE locale for predictable digit formatting.
 *
 * @param {string | number | Date} isoUtc
 * @param {string} timeZone IANA TZ, e.g. 'America/New_York'
 * @returns {string}
 */
function localHm24FromUtc(isoUtc, timeZone) {
	return new Intl.DateTimeFormat('sv-SE', {
		timeZone,
		hour: '2-digit',
		minute: '2-digit',
	}).format(new Date(isoUtc));
}

export {
	getStatusPageWithComponents,
	getStatusServices,
	addGetServiceEndpoint,
	getServicesByGroups,
	buildServiceSettingsUrl,
	normalizeAmpmTimeLabel,
	selectTime,
	localHm24FromUtc,
};
