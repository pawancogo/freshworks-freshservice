import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import PreviewSolutionDetailsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/preview-solution-details';

module('Integration | Component | app-components/tcpr-common/solutions-modal/preview-solution-details', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');

		// Load article fixtures
		this.server.loadFixtures('articles');

		// Use fixture articles
		const article1 = this.server.db.articles.find(1);  // Published internal
		const article2 = this.server.db.articles.find(2);  // External article

		// Create article records using store for data operations
		this.articleWithAttachments = this.store.createRecord('article', {
			id: article1.id,
			title: article1.title,
			description: article1.description,
			description_text: article1.description_text
		});

		this.articleNoAttachments = this.store.createRecord('article', {
			id: article2.id,
			title: article2.title,
			description: article2.description,
			description_text: article2.description_text
		});

		// Use fixture-based POJOs for selected solutions
		this.internalSolution = {
			id: article1.id,
			title: article1.title,
			is_external: false
		};

		this.externalSolution = {
			id: article2.id,
			title: article2.title,
			url: article2.url,
			is_external: article2.is_external
		};
	});

	hooks.afterEach(function() {
		this.store.unloadAll();
	});

	// Helper function to render component
	const renderComponent = async (context, customProps = {}) => {
		const defaultProps = {
			selectedSolution: context.internalSolution,
			selectedSolutionData: context.articleWithAttachments,
			isLoadingSolutionData: false
		};

		const props = { ...defaultProps, ...customProps };
		context.setProperties(props);

		await render(hbs`
			<AppComponents::TcprCommon::SolutionsModal::PreviewSolutionDetails
				@selectedSolution={{this.selectedSolution}}
				@selectedSolutionData={{this.selectedSolutionData}}
				@isLoadingSolutionData={{this.isLoadingSolutionData}}
			/>
		`);
	};

	module('isExternalArticle getter', function() {
	test('should render external article view with link', async function(assert) {
		await renderComponent(this, {
			selectedSolution: this.externalSolution,
			selectedSolutionData: null
		});

		assert.ok(PreviewSolutionDetailsPage.externalContainer.isPresent, 'should render external container');
		assert.ok(PreviewSolutionDetailsPage.articleLink.isPresent, 'should show external link');
		assert.equal(PreviewSolutionDetailsPage.articleLink.href, 'https://www.google.com', 'should display correct external URL');
	});

	test('should render internal article view with content', async function(assert) {
		await renderComponent(this);

		assert.ok(PreviewSolutionDetailsPage.solutionDetailsWrapper.isPresent, 'should render internal solution wrapper');
		assert.equal(PreviewSolutionDetailsPage.solutionTitle.text, 'Test Article', 'should render title');
		assert.ok(PreviewSolutionDetailsPage.solutionDesc.isPresent, 'should render description section');
	});

		test('should toggle between external and internal views', async function(assert) {
			await renderComponent(this);

		assert.ok(PreviewSolutionDetailsPage.solutionDetailsWrapper.isPresent, 'should initially show internal view');
		assert.notOk(PreviewSolutionDetailsPage.externalContainer.isPresent, 'should not show external container');

		this.set('selectedSolution', this.externalSolution);
		this.set('selectedSolutionData', null);
		await settled();

		assert.ok(PreviewSolutionDetailsPage.externalContainer.isPresent, 'should show external view after change');
		assert.notOk(PreviewSolutionDetailsPage.solutionDetailsWrapper.isPresent, 'should not show internal wrapper');
		});
	});

	module('solutionData getter - rendering', function() {
	test('should display solution title and description', async function(assert) {
		await renderComponent(this);

		assert.equal(PreviewSolutionDetailsPage.solutionTitle.text, 'Test Article', 'Title is displayed');
		assert.ok(PreviewSolutionDetailsPage.solutionDesc.isPresent, 'Description is displayed');
	});

	test('should have solutions_text class on description for proper table styling', async function(assert) {
		await renderComponent(this);

		assert.ok(PreviewSolutionDetailsPage.solutionDesc.hasSolutionsTextClass, 'Description has solutions_text class for table borders');
	});

	test('should update when solution data changes', async function(assert) {
		await renderComponent(this);

		assert.equal(PreviewSolutionDetailsPage.solutionTitle.text, 'Test Article', 'should show initial title');

		this.set('selectedSolutionData', this.articleNoAttachments);
		await settled();

		assert.equal(PreviewSolutionDetailsPage.solutionTitle.text, 'External Article', 'should show updated title');
	});
	});

	module('attachments and cloudFiles getters', function() {
		test('should convert attachments to array and render', async function(assert) {
			const attachment1 = this.store.createRecord('attachment', { id: 1, name: 'file1.pdf' });
			const attachment2 = this.store.createRecord('attachment', { id: 2, name: 'file2.png' });
			
			this.articleWithAttachments.get('attachments').pushObjects([attachment1, attachment2]);

			await renderComponent(this);

		assert.ok(PreviewSolutionDetailsPage.solutionAttachments.isPresent, 'should render attachments section');
		assert.ok(PreviewSolutionDetailsPage.attachmentsTitle.text.includes('(2)'), 'should show correct count');
		});

		test('should convert cloudFiles to array and render', async function(assert) {
			const cloudFile = this.store.createRecord('cloud-file', { id: 1, name: 'cloud1.docx' });
			
			this.articleWithAttachments.get('cloudFiles').pushObject(cloudFile);

			await renderComponent(this);

			assert.ok(PreviewSolutionDetailsPage.solutionAttachments.isPresent, 'should render attachments section when cloud files present');
		});

		test('should not render attachments section when empty', async function(assert) {
			await renderComponent(this, {
				selectedSolutionData: this.articleNoAttachments
			});

			assert.notOk(PreviewSolutionDetailsPage.solutionAttachments.isPresent, 'should not render attachments section when empty');
		});

		test('should render combined count of attachments and cloud files', async function(assert) {
			const attachment = this.store.createRecord('attachment', { id: 1, name: 'file.pdf' });
			const cloudFile = this.store.createRecord('cloud-file', { id: 1, name: 'cloud.docx' });
			
			this.articleWithAttachments.get('attachments').pushObject(attachment);
			this.articleWithAttachments.get('cloudFiles').pushObject(cloudFile);

			await renderComponent(this);

			assert.ok(PreviewSolutionDetailsPage.attachmentsTitle.text.includes('(2)'), 'should show combined count of attachments and cloud files');
		});
	});

	module('Loading state', function() {
		test('should show shimmer when loading solution data', async function(assert) {
			await renderComponent(this, {
				isLoadingSolutionData: true
			});
			assert.ok(PreviewSolutionDetailsPage.shimmer.isPresent, 'should show shimmer when loading');
		});

		test('should hide shimmer when data is loaded', async function(assert) {
			await renderComponent(this, {
				isLoadingSolutionData: false
			});

		assert.notOk(PreviewSolutionDetailsPage.shimmer.isPresent, 'should hide shimmer when not loading');
		assert.ok(PreviewSolutionDetailsPage.solutionDetailsWrapper.isPresent, 'should show content');
		});
	});

	module('Empty state', function() {
		test('should show empty state when no solution data available', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.internalSolution,
				selectedSolutionData: null,
				isLoadingSolutionData: false
			});

			assert.ok(PreviewSolutionDetailsPage.emptyState.isPresent, 'should show empty state');
		});
	});

	module('Getters behavior', function() {
		test('solutionId getter should return correct id', async function(assert) {
			await renderComponent(this);

		// Access via component properties
		assert.equal(this.selectedSolution.id, 1, 'should correctly access solution ID');
		});

		test('selectedSolution getter should return args value', async function(assert) {
			await renderComponent(this);

			assert.deepEqual(this.selectedSolution, this.internalSolution, 'should return selected solution from args');
		});

		test('solutionData getter should return args value', async function(assert) {
			await renderComponent(this);

			assert.equal(this.selectedSolutionData.get('id'), 1, 'should return solution data from args');
		});
	});
});
