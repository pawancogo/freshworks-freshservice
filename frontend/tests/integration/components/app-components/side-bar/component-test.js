import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from "freshservice/tests/lib/intl";

import SidebarPageObject from 'freshservice/tests/pages/components/app-components/side-bar';
import { sidebar } from 'freshservice/tests/integration/components/app-components/side-bar/test-data';

const SIDEBAR = create(SidebarPageObject);

module('Integration | Component | app-components/side-bar', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks, {
		fs: {
			common: {
				title: 'title',
				description1: 'description1',
				description2: 'description2',
				link: 'link'
			}
		}
	});

	const renderComponent = () => {
		return render(hbs`
			<AppComponents::SideBar
				@sidebar = {{this.sidebar}}
			/>
		`);
	}

	test('it renders', async function (assert) {
		set(this, 'sidebar', sidebar);
		await renderComponent();
		assert.equal(SIDEBAR.sidebarSections.length, sidebar.length, 'renders all side bar sections successfully');
		const sidebarSectionWithoutLink = sidebar[0];
		const sidebarSectionWithLink = sidebar[1];
		assert.equal(SIDEBAR.sidebarSections[0].header.text, sidebarSectionWithoutLink.title, 'renders sidebar header successfully');
		assert.equal(SIDEBAR.sidebarSections[0].descriptions.length, sidebarSectionWithoutLink.description.length, 'renders all descriptions successfully');
		assert.equal(SIDEBAR.sidebarSections[0].descriptions[0].text, sidebarSectionWithoutLink.description[0].text, 'renders description content successfully');
		//when no link is provided
		assert.ok(SIDEBAR.sidebarSections[0].link.isHidden, 'link is not rendered');

		// when link is provided
		assert.equal(SIDEBAR.sidebarSections[1].link.text, sidebarSectionWithLink.link.name, 'renders link successfully');
		assert.equal(SIDEBAR.sidebarSections[1].link.url, sidebarSectionWithLink.link.url, 'link url is rendered successfully');
		assert.ok(SIDEBAR.sidebarSections[1].link.icon.isVisible, 'link icon is rendered successfully');

		//when link but without icon
		assert.ok(SIDEBAR.sidebarSections[2].link.icon.isHidden, 'link icon is not present');
	});
});
