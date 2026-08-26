import ApplicationSerializer from '../application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import {
	BADGE_STYLES,
	BADGE_STYLE_FIELDS_MAP
} from 'freshservice/constants/admin/status-page/embeds/badge';
import StatusAttachmentSerializerUtil from 'freshservice/utils/modules/status-page/status-attachment';

export default class StatusPageBadgeSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		logo: {
			serialize: 'records',
			deserialize: 'records',
		}
	};

	modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'badge' || payloadKey === 'badges') {
			return super.modelNameFromPayloadKey(`status-page/${payloadKey}`);
		} else {
			return super.modelNameFromPayloadKey(...arguments);
		}
	}

	/**
	 *
	 * @param {badge-settings<fragment>} settings
	 * @param {number} style
	 * This method returns the badge settings by badge style
	 */
	filterSettingsByBadgeStyle(settings = {}, style) {
		const badgeStyleFields = BADGE_STYLE_FIELDS_MAP[style];
		const requiredSettingsAttrs = badgeStyleFields.reduce((attrs, fieldName) => {
			if(fieldName.startsWith('settings.')) {
				attrs.push(fieldName.substring(9)) // length of 'settings.' -> 9
			}
			return attrs;
		}, []);
		return requiredSettingsAttrs.reduce((filteredSettings, fieldName) => {
			filteredSettings[fieldName] = settings[fieldName];
			return filteredSettings;
		}, {});
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		const style = snapshot.attr('style');
		if(json.settings) {
			json.settings = this.filterSettingsByBadgeStyle(json.settings, style);
		}
		if(style === BADGE_STYLES.TILE) {
			StatusAttachmentSerializerUtil.serialize(json, ['logo']);
		} else {
			delete json.logo;
		}

		return json;
	}

	normalize(store, fieldHash) {
		StatusAttachmentSerializerUtil.normalize(fieldHash, ['logo']);
		return super.normalize(store, fieldHash);
	}
}
