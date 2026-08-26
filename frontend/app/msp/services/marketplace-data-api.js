import MarketplaceDataApi from 'freshservice/services/marketplace-data-api';
import { isBlank } from '@ember/utils';
import { BELONGS_TO_WORKSPACE_IDS_MAP } from 'freshservice/constants/marketplace-data-util';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspMarketplaceDataApi extends MarketplaceDataApi {
    @extendForMSP(EXTENSION_TYPE.CHILD)
    getContext(page, attribute, context) {
		let record = this.getRecord(page, context);
        if (page == 'contact') {
			/**
			 * Since attribute is requester, have directly fetched from the requester model in contact details page.
			 */
			if(attribute == 'requester') {
				return record.id;
			}
            /**
             * In requester serializer for msp, we have object for departmentId and hence we are doing this conversion
             */
			if (attribute == 'department') {
				return record.departmentId?.id;
			}
		}
		return super.getContext(page, attribute, context);
	}

    @extendForMSP(EXTENSION_TYPE.CHILD)
    formatData(data, keyMap, attribute) {
        if(!(isBlank(attribute) || isBlank(keyMap) || Array.isArray(keyMap))) {
            if(BELONGS_TO_WORKSPACE_IDS_MAP[attribute]) {
                var userObj = keyMap.user || keyMap;
                userObj['belongs_to_workspace_ids'] = BELONGS_TO_WORKSPACE_IDS_MAP[attribute];
            }
            if(attribute === 'department') {
                delete keyMap.head_id;
                delete keyMap.prime_user_id;
                delete keyMap.head_name;
                delete keyMap.prime_user_name;
            }
            if(attribute === 'requester') {
							keyMap.email = data[keyMap.email] ? keyMap.email : 'primaryEmail';
                            keyMap.location_name = data[keyMap.locationName] ? keyMap.locationName : 'location.name';
            }
        }
        return super.formatData(data, keyMap, attribute);
    }
}
