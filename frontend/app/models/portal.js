import Model, { attr } from '@ember-data/model';
import { A } from '@ember/array';

export default class PortalModel extends Model {
	@attr('string') name;
	@attr('string') description;
	@attr('string') logo;
	@attr('boolean') mainPortal;
	@attr('boolean') portalDesigner;
	@attr('boolean') continueCustomization;
	@attr('string', {
		defaultValue() {
			return '';
		}
	}) portalUrl;
	@attr('raw', {
		defaultValue() {
			return A([]);
		}
	}) workspaces;
	@attr('raw') department;
	@attr('number') workspacesCount;
	@attr('boolean') mappedOnlyToThisWorkspace;
	@attr('string', { defaultValue: 'all' }) mappedWorkspaces;
}