import { attr } from '@ember-data/model';
import User from './user';
import { inject as service } from "@ember/service";
import { htmlSafe } from '@ember/template';
export default class Agent extends User {
	@service() intl;

	@attr("boolean") available;
	@attr("date", { readOnly: true }) availableSince;
	@attr("boolean") isAssumedUser;
	@attr() abilities;
	@attr() preferences;
	@attr('string') apiKey;
	@attr('string') email;
	@attr() avatarUrl;

	// Below attributes are cross checked with API documentation
	@attr("date", { readOnly: true }) lastActiveAt;
	@attr("date", { readOnly: true }) lastLoginAt;
	@attr("boolean") occasional;
	@attr('string') signature;
	@attr() groupIds;
	@attr() roleIds;
	@attr() abilities;
	@attr() preferences;
	@attr('string') apiKey;
	@attr('number') workScheduleId;
	@attr('number') scoreboardLevelId;
	@attr('date', { readOnly: true }) lastActiveAt;
	@attr('date', { readOnly: true }) lastLoginAt;
	@attr() scopes;
	@attr() memberOf;
	@attr() observerOf;
	@attr() workspaceIds;
	@attr("boolean", { defaultValue: false }) businessAgent;

	// Default Meta
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('number') skillCount;

	get nameWithType() {
		return htmlSafe(`
			<div>${this.name} <span class="text-sec-small">(${this.intl.t('fs.common.agent')})</span></div>
			<div class="text-sec-small">${this.email}</div>
		`)
	}
	
	get nameWithEmail() {
		return htmlSafe(`
			<div>${this.displayName}</div>
			<div class="text-sec-small">${this.email}</div>
		`)
	}
}
