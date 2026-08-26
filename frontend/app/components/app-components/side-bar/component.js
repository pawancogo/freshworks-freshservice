import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import translatePaths from 'freshservice/utils/translate-path-value';

/**
 * @description This component is used to render the sidebar of a page
 * @parameter sidebar: Array<SidebarObject:Object>
 * SidebarObject:
 *	{
			title: string, Ex: 'fs.common.title',
			description: Array, Ex: [
				{
					text: string, 'fs.common.description1',
				},
				{
					text: string, 'fs.common.description1',
				},
			],
			link: Object Ex: {
				url: string, Ex: 'http://example.com'
				name: string, Ex: 'fs.common.name',
				withoutIcon: true<Optional>,
				icon: 'lock' <Optional>
			}
		}
 * }
 */

export default class AppComponentsSideBarComponent extends Component {
	@service intl;

	@reads('args.sidebar') sidebar;

	sidebarContent;

	constructor() {
		super(...arguments);
		this.sidebarContent = translatePaths(this.sidebar, this.intl);
	}
}
