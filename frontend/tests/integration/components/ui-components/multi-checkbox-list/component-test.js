import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import multiCheckboxList from 'freshservice/tests/pages/components/ui-components/multi-checkbox-list/multi-checkbox-list';


const mockListData = [
	{
		id: 101,
		name: "test 1",
		selected: false,
		disabled: false
	},
	{
		id: 102,
		name: "test 2",
		selected: false,
		disabled: false
	}
]

module('Integration | Component | Ui-Components | Multi-Checkbox-List', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(assert) {
		this.setProperties({
			data: mockListData,
			loadMoreData: function() {
				assert.ok("Load more data cb is called")
			},
			updateFn: function(data) {
				assert.notDeepEqual(data, mockListData);
			}
		})
	})

  test('Should show loader while data is loading', async function(assert) {

    await render(hbs`
				<UiComponents::MultiCheckboxList
					@showLoader={{true}} />
		`);
    assert.equal(multiCheckboxList.isLoaderVisible, true);
  });

	test('Should select the checkbox and invoke update cb function', async function(assert) {

    await render(hbs`
				<UiComponents::MultiCheckboxList
					@updateFn={{this.updateFn}}
					@showLoader={{false}}
					@data={{this.data}} as |rowData|>
					<div>{{rowData.name}}</div>
				</UiComponents::MultiCheckboxList>
		`);

		await multiCheckboxList.selectFirstCardCheckBox();
    assert.equal(multiCheckboxList.isFirstCardCheckboxSelected, true);
		assert.expect(2, "Expecting assertion for updateFn cb");
  });

	test('Should select all the cards on click of select all checkbox', async function(assert) {
		this.setProperties({
			updateFn: function(data) {
				const allItemsSelected = data.every(item => item.selected);
				if(allItemsSelected) {
					assert.ok("All items are selected");
				}
			}
		})

    await render(hbs`
				<UiComponents::MultiCheckboxList
					@loadingMoreData={{this.loadingMoreData}}
					@updateFn={{this.updateFn}}
					@showLoader={{false}}
					@data={{this.data}} as |rowData|>
					<div>{{rowData.name}}</div>
				</UiComponents::MultiCheckboxList>
		`);

		await multiCheckboxList.clickSelectAllCheckbox();
    assert.expect(1, "Expecting the assertion for all items selected");
		assert.equal(multiCheckboxList.isSelectAllCheckboxSelected, true, "Select all checkbox is checked");
  });

	test('Should show the load more button and invoke the load more cb on click of it', async function(assert) {

    await render(hbs`
				<UiComponents::MultiCheckboxList
					@loadMoreData={{this.loadMoreData}}
					@showLoadMore={{true}}
					@showLoader={{false}}
					@data={{this.data}} as |rowData|>
					<div>{{rowData.name}}</div>
				</UiComponents::MultiCheckboxList>
		`);

		await multiCheckboxList.clickLoadMoreBtn();
    assert.expect(1, "Expecting the assertion for load more cb invoked");
  });
});
