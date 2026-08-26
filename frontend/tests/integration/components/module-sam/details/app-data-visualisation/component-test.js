import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { jsonStringify } from 'freshservice/utils/common';
import sinon from 'sinon';
import sams from 'freshservice/mirage/fixtures/sams';
import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const PROGRESS_BAR_COUNT = {
  left: 3,
  right: 2
}

const ZOOM_DATA = {
  'overview': [{
      'key': 'account_type',
      'value': 'base'
    },
    {
      'key': 'account_plan',
      'value': 'monthly'
    }
  ],
  'graph_data': [{
      'name': 'zoom_rooms',
      'description': '1000_participants',
      'type': 'line',
      'data': [18, 10],
      'metric': 'hosts'
    }
  ],
  'last_sync_date': '2020-02-10T08:28:29Z'
};
const SALESFORCE_DATA_NESTED = {
  'overview': [{
      'key': 'account_type',
      'value': 'base'
    },
    {
      'key': 'account_plan',
      'value': 'monthly'
    }
  ],
  'graph_data': [{
      "name": "MICROSOFT 365 BUSINESS PREMIUM",
      "type": "line",
      "data": [
          25,
          3
      ],
      "metric": "Licenses Consumed",
      "description": null
  },
  {
      "name": "MICROSOFT TEAMS EXPLORATORY",
      "type": "line",
      "data": [
          100,
          12
      ],
      "metric": "Licenses Consumed",
      "description": null
  }
  ],
  'last_sync_date': '2020-02-10T08:28:29Z'
};
const ZOOM_PRO_DATA = {
  'overview': [{
      'key': 'account_type',
      'value': 'base'
    },
    {
      'key': 'account_plan',
      'value': 'monthly'
    }
  ],
  'graph_data': [{
      'name': 'Base Plan',
      'description': '1000_participants',
      'type': 'line',
      'data': [18, 10],
      'metric': 'hosts'
    },
    {
      'name': 'Zoom Room Plans',
      'description': '500_participants',
      'type': 'line',
      'data': [10, 10],
      'metric': ''
    },{
      'name': 'Webinar Plans',
      'description': '1000_participants',
      'type': 'line',
      'data': [18, 20],
      'metric': 'hosts'
    },
    {
      'name': 'Large Meeting Plans',
      'description': '',
      'type': 'line',
      'data': [100, 98],
      'metric': ''
    },
    {
      'name': 'Free Storage',
      'description': '',
      'type': 'line',
      'data': [100, 98],
      'metric': ''
    }
  ],
  'last_sync_date': '2020-02-10T08:28:29Z'
};

module('Integration | Component | module-sam | details | app-data-visualisation', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  test('it should render a card with progress chart when proper data is passed to the component', async function(assert) {

    // Arrange
    this.set('data', ZOOM_DATA);

    // Act
    await render(hbs`<ModuleSam::Details::AppDataVisualisation
      @data =	{{this.data}}
    />`);

    // Assert
    assert.ok(samDetails.progressChart.isChartVisible);
    assert.ok(samDetails.isLeftColVisible);
    assert.notOk(samDetails.isRightColVisible);
  });

  test('it should render a card with progress chart with nested data when proper data is passed to the component', async function(assert) {

    // Arrange
    this.set('data', SALESFORCE_DATA_NESTED);

    // Act
    await render(hbs`<ModuleSam::Details::AppDataVisualisation
      @data =	{{this.data}}
    />`);

    // Assert
    assert.ok(samDetails.progressChart.isChartVisible);
    assert.ok(samDetails.isLeftColVisible);
    assert.notOk(samDetails.isRightColVisible);
  });

  test('it should split the data into two and render in two columns when number of bars to draw is more than 4', async function(assert) {

    // Arrange
    this.set('data', ZOOM_PRO_DATA);

    // Act
    await render(hbs`<ModuleSam::Details::AppDataVisualisation
      @data =	{{this.data}}
    />`);

    // Assert
    assert.ok(samDetails.isLeftColVisible);
    assert.ok(samDetails.isRightColVisible);
    assert.equal(samDetails.leftProgressBars.length, PROGRESS_BAR_COUNT.left);
    assert.equal(samDetails.rightProgressBars.length, PROGRESS_BAR_COUNT.right);
  });

  test('it should display view more option only if the number of records are more than 12', async function(assert) {

    // Arrange
    const data = sams.find((app) => app.id === 3).additional_data;
    this.set('data', data.graph_data.slice(0, 12));

    // Act
    await render(hbs`<ModuleSam::Details::AppDataVisualisation @data =	{{this.data}}/>`);

    // Assert
    assert.notOk(samDetails.isViewMoreButtonVisible, 'View more button should not be visible');
    this.set('data', data);
    assert.ok(samDetails.isViewMoreButtonVisible, 'View more button should be visible');
  });

  test('it should display all the records on sidepane view', async function(assert) {
    const data = sams.find((app) => app.id === 3).additional_data;
    this.set('data', data);
    await render(hbs`
      <UiComponents::UiModal
				@toggleModal        = {{true}}
				@closeOnEscape      = {{true}}
				@showSubmit         = {{false}}
				@defaultModal       = {{false}}
				@modalClassBindings = 'sam license-plan-metric-modal'
				@sideModalDirection = 'right'
				@ariaLabel          = {{t 'fs.dashboard.announcements.title'}}
				@closeOnOutsideClick= {{false}} as |modal|>
				<ModuleSam::Details::appDataVisualisation
					@data				=	{{this.data}}
					@displayAllRecords	=	{{true}}
					@modalView			=	{{modal}}/>
			</UiComponents::UiModal>
    `);
    assert.ok(samDetails.licenseMetricProgressBars, this.data.graph_data.length, 'All the items should be rendered');
	});

  test('should be able to navigate to user view when clicking on a row if feature flag is enabled', async function(assert) {
    const onClickSpy = sinon.spy();
    const data = sams.find((app) => app.id === 3).additional_data;
    const queryParams = {
			filter: jsonStringify([{
				condition: 'license_type',
				operator: 'is_in',
				value: data.graph_data[0].name
			}]),
			page: 1, per_page: 20,
			view_name: 'all', view_override: null
		};
    this.setProperties({
      data: data, navigateToUserView: onClickSpy
    });
    await render(hbs`<ModuleSam::Details::AppDataVisualisation @data = {{this.data}} @navigateToUserView = {{this.navigateToUserView}}/>`);
    await samDetails.graphItems[0].click();
    assert.ok(onClickSpy.calledOnceWith(queryParams), "On clicking progress bar event should be triggered and args should match");
  });

  test("should trigger view more action on clicking view more button", async function(assert) {
    const onViewMoreSpy = sinon.spy();
    const data = sams.find((app) => app.id === 3).additional_data;
    this.setProperties({
      data: data, onViewMore: onViewMoreSpy
    });
    await render(hbs`<ModuleSam::Details::AppDataVisualisation @data = {{this.data}} @onViewMore = {{this.onViewMore}}/>`);
    await samDetails.viewMoreButton();
    assert.ok(onViewMoreSpy.calledOnce, "On clicking view more button onViewMore action is triggered");
  });
});
