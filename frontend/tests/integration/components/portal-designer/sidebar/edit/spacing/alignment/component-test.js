import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render , click, settled} from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';



const ALIGNMENT_OPTIONS = {
	left: 'left',
	right: 'right',
	center: 'center'
};

const MOCK_SELECTION_DATA = { styleData: { marginTop: '0px' }, id: 'test' };

const MOCK_ARGS = {
	template: undefined,
	elementId: 'test',
	attributeName: 'class',
	oldValue: undefined,
	newValue: ALIGNMENT_OPTIONS.center
}

module('Integration | Component | portal-designer/sidebar/edit/spacing/alignment', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.server.loadFixtures('languages');
		this.builder = this.owner.lookup('service:portal-builder');
		this.builder.selection.data = MOCK_SELECTION_DATA;
		this.builder.sendToPortal = function () {
			//do nothing
		}
		this.builder.replaceAttributeValue = function () {
			//do nothing
		}
	})

	test('it renders Spacing input component', async function (assert) {

		this.set('selectionStyle', {
			alignment: ALIGNMENT_OPTIONS.top
		})
		await render(hbs`
			<PortalDesigner::Sidebar::Edit::Spacing::Alignment
				@alignment={{@selectionStyle.alignment}}
			/>`);

		assert.ok(true);
		assert.dom('.alignment-container').exists();
		assert.dom('.alignment-container').exists();
		assert.dom('.left').exists();
		assert.dom('.right').exists()
		assert.dom('.center').exists()
	});

	test('it renders Spacing input and triggers onclick event', async function (assert) {

		this.set('selectionStyle', {
			alignment: ALIGNMENT_OPTIONS.left
		})

		const replaceAttributeValueSpy = sinon.spy();

		this.builder.replaceAttributeValue = replaceAttributeValueSpy;

		await render(hbs`
			<PortalDesigner::Sidebar::Edit::Spacing::Alignment
				@alignment={{@selectionStyle.alignment}}
			/>`);
		assert.dom('.left').exists();
		assert.dom('.right').exists()
		assert.dom('.center').exists()
		await click('.center');
		assert.ok(replaceAttributeValueSpy.withArgs(MOCK_ARGS).calledOnce, 'callback method relaceAttribute should be called once')
	});

	test('it updates alignment when the alignment prop changes', async function (assert) {
		this.set('selectionStyle', {
		  alignment: ALIGNMENT_OPTIONS.left
		});
	  
		await render(hbs`
		  <PortalDesigner::Sidebar::Edit::Spacing::Alignment
			@alignment={{this.selectionStyle.alignment}}
		  />
		`);
	  
		assert.dom('.left.active').exists();
		this.set('selectionStyle', {
		  alignment: ALIGNMENT_OPTIONS.right
		});	  
		await settled();
		assert.dom('.right.active').exists();
	  });

});
