import { getStatusPageDomainSuffix } from 'freshservice/utils/status-page/create';

import {
	SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_DEVELOPMENT,
	SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_PRODUCTION,
} from 'freshservice/constants/admin/status-page/subscriber';

function getSubscribersCSVDownloadURL(full_domain) {
	const domainSuffix = getStatusPageDomainSuffix(full_domain);
	return (window.APP_ENV === 'development' ||  window.APP_ENV === 'staging')
		? SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_DEVELOPMENT.replace(
				'{domainSuffix}',
				domainSuffix
		  )
		: SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_PRODUCTION;
}

export { getSubscribersCSVDownloadURL };
