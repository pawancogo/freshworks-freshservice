import ENV from 'freshservice/config/environment';
import TimeUtil from "freshservice/utils/time-util";
import { MKP_AWS_DISCOVERY_APP_CONFIG } from 'freshservice/constants/assets/cloud-assets-list-view';

const ASSET_STATE = [
    { name: "In Use",        id: "1" },
    { name: "Missing",       id: "2" },
    { name: "In Transit",    id: "3" },
    { name: "In Stock",      id: "4" },
    { name: "Retired",       id: "5" },
    { name: "Reserved",      id: "6" }
]

const  ASSET_STAGE = [
    { name: "fs.tickets.assets.requested",              id: "1" },
    { name: "fs.tickets.assets.delivered",              id: "2" },
    { name: "fs.tickets.assets.fulfilled",              id: "4" },
    { name: "fs.tickets.assets.partially_fulfilled",    id: "5" }
]

// avoid using this util, use minDate & maxDate
let yearRange = TimeUtil.getStartEndYear(10, 10);

const DATE_OPTIONS = {
    dateFormat: "",
    allowClear: false,
    startYear: yearRange['startYear'],
    endYear: yearRange['endYear'],
    placeholder: {
        date: "",
        time: 'HH:mm'
    },
    triggerUpdate: true
}

const FORM_OPTIONS ={
    firstOption: '00:00',
    lastOption: '00:00',
    step: '00:15',
    twentyFourHrFormat: ""
}

const SEARCH_URLS = {
    DEPARTMENT_SERACH_URL       : `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/search/autocomplete/departments`,
    REQUESTER_SEARCH_URL        : `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/search/autocomplete/requesters?dept_id={deptId}`,
    DEPARTMNET_LOOKUP_URL       : `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/search/autocomplete/departments?q={q}&qf=value`,
    REQUESTER_LOOKUP_URL        : `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/search/autocomplete/requesters?q={q}&qf=value&dept_id={deptId}`
}

const TOASTR_TIMEOUT = 30000;

const CMDB_REQUEST_ID_KEY_BY_MODULE = {
    'ticket': 'cmdb_req_id',
    'problem': 'cmdb_request_id',
    'change': 'cmdb_request_id',
    'release': 'cmdb_request_id'
}

/**
 * @callback boolean [if app is installed, if app is installed and updated]
*/
const handleMkpAppUpdateStatus = async (marketplaceAdapter, page, callback) => {
    try {
        if(!marketplaceAdapter.isMarketplaceScriptInitialized) {
            await marketplaceAdapter.initializeMarketplaceManager({ page });
        }
        const data = await marketplaceAdapter.marketplaceManager.getCollections({ name: 'cloud_discovery', include: 'installed'});
        const app = data.apps.find(app => app.name === 'aws_cloud_discovery');
        callback(app.installed, app.installed && app.latestVersionId >= MKP_AWS_DISCOVERY_APP_CONFIG[window.APP_ENV]?.appId, app.id);
        
    } catch {
        callback(false, false);
    }
}

export {
    ASSET_STATE,
    ASSET_STAGE,
    DATE_OPTIONS,
    FORM_OPTIONS,
    SEARCH_URLS,
    TOASTR_TIMEOUT,
    CMDB_REQUEST_ID_KEY_BY_MODULE,
    handleMkpAppUpdateStatus
}
