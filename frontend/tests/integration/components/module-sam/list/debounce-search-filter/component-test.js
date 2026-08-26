import { /*module,*/ test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';

import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

const SEARCHTEXT = 'freshservice';
const DEBOUNCETEXT = 'fres';

skip('Integration | Component | module-sam | list | debounce-search-filter', function(hooks) {
	setupRenderingTest(hooks);

	test('it should trigger triggerSearch with search text on sending the input value', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('triggerSearch', spy);
		this.set('placeholder', 'sample placeholder');

		// Act
		await render(hbs`<ModuleSam::List::DebounceSearchFilter
			@dataTestId			=	"sam-dt-search-field"
			@triggerSearch	=	{{triggerSearch}}
			@placeholder	=	{{placeholder}}
			@value			=	{{value}}
		/>`);

		await samList.searchSoftare(SEARCHTEXT);

		// Assert
		assert.ok(spy.calledWith(SEARCHTEXT));
	});

	test('it should not trigger triggerSearch when search text length is less than 2', async function(assert) {
		// Arrange - zero assetions expected as triggerSearch should not be called
		let spy = sinon.spy();

		this.set('triggerSearch', spy);
		this.set('placeholder', 'sample placeholder');

		// Act
		await render(hbs`<ModuleSam::List::DebounceSearchFilter
			@dataTestId			=	"sam-dt-search-field"
			@triggerSearch	=	{{triggerSearch}}
			@placeholder	=	{{placeholder}}
			@value			=	{{value}}
		/>`);

		await samList.searchSoftare('f');

		// Assert
		assert.ok(spy.notCalled);
	});

	test('it should trigger triggerSearch only with a debounce of 350ms', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('triggerSearch', spy);
		this.set('placeholder', 'sample placeholder');

		// Act
		await render(hbs`<ModuleSam::List::DebounceSearchFilter
			@dataTestId			=	"sam-dt-search-field"
			@triggerSearch	=	{{triggerSearch}}
			@placeholder	=	{{placeholder}}
			@value			=	{{value}}
		/>`);

		// the first two attempts will be ignored here due to the debounce time specified
		samList.searchSoftare('fr');
		samList.searchSoftare('fre');
		await samList.searchSoftare(DEBOUNCETEXT);

		assert.ok(spy.calledOnce);
		assert.ok(spy.calledWith(DEBOUNCETEXT));
	});

});
