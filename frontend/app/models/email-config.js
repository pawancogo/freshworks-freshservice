import Model from '@ember-data/model';
import attr from 'ember-data/attr';

export default class EmailConfigModel extends Model {
    @attr('string') name;
    @attr('string') replyEmail;
    @attr('string') toEmail;
    @attr('boolean') active;
    @attr('boolean') primaryRole;
    @attr('number') groupId;
    @attr('number') departmentId;
    @attr('date') createdAt;
    @attr('date') updatedAt;
    @attr('number') workspaceId;
}