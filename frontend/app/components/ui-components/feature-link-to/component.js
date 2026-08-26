/*
* Component: FeatureLinkTo

* Description:
* 	Component for dynamic link to.
*		By default this component will check for 'feature(permanent)'
*
* Options :
*		1. feature(mandatory) 				= feature name to check
*		2. checkForTempFeature 				= if the feature is a temp feature(used for erm flags also)
*		3. checkIfAgentHasBetaFeature = if beta feature to be checked at agent level
*		4. userPreferenceKey 					= key which the user has in the preferences object. [Mandatory for #3]
*		5. routeModel									=	model number
*		6. route											=	ember route (ex: ticket.show)
*		7. query											=	any query params to be sent to the ember route
*		8. class											= class names for the link
*		9. href												=	link href
*
*/

import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

const GAFeatures = ['ticket', 'problem', 'change', 'release'];

export default class FeatureLinkTo extends Component {
	@service currentAccount;
	@service currentUser;

	feature = this.args.feature;
	module = this.args.module;

	get hasFeature() {
		// Global Availability check
		if(GAFeatures.includes(this.module)) return true;

		if (!this.feature) return false;

		if (this.args.checkForTempFeature) {
			return this.currentAccount.hasTempFeature(this.feature);
		} else if(this.args.checkIfAgentHasBetaFeature) {
			return this.currentUser.hasBetaFeatureEnabled(this.feature, this.args.userPreferenceKey);
		}

		return this.currentAccount.hasFeature(this.feature);
	}

	get query() {
		return this.args.query || {};
	}
}
