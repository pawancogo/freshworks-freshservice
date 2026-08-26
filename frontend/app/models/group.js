import Model, { attr, hasMany } from '@ember-data/model';
import { htmlSafe } from '@ember/template';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

export default class Group extends Model {
    @service() intl;

    @attr('string') name;
    @attr('string') description;
    @attr('number') escalateTo;
    @attr('string') unassignedFor;
    @attr() agentIds;
    @attr() members;
    @attr('number') businessHoursId;
    @attr('date', { readOnly: true }) createdAt;
    @attr('date', { readOnly: true }) updatedAt;
    @attr('boolean') autoTicketAssign;
    @hasMany('agent', { async: false }) agents;
    @attr('number') ocsScheduleId;
    @attr('number') workspaceId;
    @attr('boolean') restricted;

    @reads('name') displayName;

    get nameWithType() {
        return htmlSafe(`
			<div>${this.name} <span class="text-sec-small">(${this.intl.t('fs.common.agent_group')})</span></div>
		`)
    }
}
