import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import SummaryCarousel from 'freshservice/tests/pages/components/app-components/summary-carousel';
import { associateChangesEndpoint } from 'freshservice/tests/integration/helpers/associations/index';

module(
	'Integration | Component | app-components/summary-carousel',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.server.createList('change', 3);
			this.filteredSuggestionsList = await this.store.findAll('change');
			let sinon = getSinonContext();
			this.setProperties({
				cancelDetailsModal: sinon.spy(),
				addChangeAsRootCause: sinon.spy(),
			});

			this.summaryConfig = {
				moduleName: 'change',
				detailsRoute: 'changes.show',
				summaryComponent: 'app-components/tcpr-common/summary-details/change',
				areFormFieldsRequired: true
			};

			//load agents
			const agentsGroups = this.owner.lookup('service:agents-groups');
			await agentsGroups.taskInstance;
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::SummaryCarousel
				@toggleModal={{true}}
        @items={{this.filteredSuggestionsList}}
        @config={{this.summaryConfig}}
				@onCancel={{this.cancelDetailsModal}}
		    @onSubmit={{this.addChangeAsRootCause}}
				@editPermission={{true}}
      />`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.ok(
				SummaryCarousel.container.header.isVisible,
				'The summary carousel header is rendered'
			);
			assert.ok(
				SummaryCarousel.container.header.titleSection.title.isVisible,
				'The summary carousel tcpr module title is rendered'
			);
			assert.ok(
				SummaryCarousel.container.header.carouselSection.nextBtn.isVisible,
				'The summary carousel next button is rendered'
			);
			assert.ok(
				SummaryCarousel.container.header.carouselSection.prevBtn.isVisible,
				'The summary carousel next button is rendered'
			);
			assert.ok(
				SummaryCarousel.footer.cancelBtn.isVisible,
				'The summary carousel cancel button is rendered'
			);
			assert.ok(
				SummaryCarousel.footer.submitBtn.isVisible,
				'The summary carousel submit button is rendered'
			);
		});

		test('should render next and previous item after clicking those respective buttons', async function (assert) {
			await renderComponent();
			assert.ok(
				SummaryCarousel.container.header.carouselSection.prevBtn.isDisabled,
				'Previous carousel button is disabled for the first item'
			);
			await SummaryCarousel.container.header.carouselSection.nextBtn.click();
			await SummaryCarousel.container.header.carouselSection.nextBtn.click();
			assert.equal(
				SummaryCarousel.container.header.titleSection.detailsLink.text,
				'#CHN-3',
				'Traversed to last item and showed the details route'
			);
			assert.ok(
				SummaryCarousel.container.header.carouselSection.nextBtn.isDisabled,
				'Next carousel button is disabled for the last item'
			);
			await SummaryCarousel.container.header.carouselSection.prevBtn.click();
			assert.equal(
				SummaryCarousel.container.header.titleSection.detailsLink.text,
				'#CHN-2',
				'Traversed to previous item and showed the details route'
			);
		});

		test('should render the passed current item', async function (assert) {
			await render(hbs`
      <AppComponents::SummaryCarousel
				@toggleModal={{true}}
				@currentPosition={{1}}
        @items={{this.filteredSuggestionsList}}
        @config={{this.summaryConfig}}
				@onCancel={{this.cancelDetailsModal}}
		    @onSubmit={{this.addChangeAsRootCause}}
      />`);
			assert.equal(
				SummaryCarousel.container.header.titleSection.detailsLink.text,
				'#CHN-2',
				'Rendered second item which is passed as currentItem in the argument'
			);
		});

		test('should add a change as the root cause', async function (assert) {
			associateChangesEndpoint.call(this);
			await renderComponent();
			await SummaryCarousel.footer.submitBtn.click();

			// Assert
			assert.ok(
				this.addChangeAsRootCause.calledWith(this.filteredSuggestionsList.firstObject),
				'Change added as root cause'
			);
		});

		test('should cancel the modal', async function (assert) {
			await renderComponent();
			await SummaryCarousel.footer.cancelBtn.click();

			// Assert
			assert.ok(this.cancelDetailsModal.calledOnce, 'Modal is cancelled');
		});
	}
);
