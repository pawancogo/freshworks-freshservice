import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { TICKET_VIEW, TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';
import AttachmentCarouselComponent from 'freshservice/tests/pages/components/app-components/attachment-carousel';

const ATTACHMENTS = [
	{
		created_at: "2023-01-13T13:04:01+05:30",
		updated_at: "2023-01-13T13:04:18+05:30",
		name: "Price.png",
		attachmentUrl:
			"https://website-assets-fw.freshworks.com/attachments/cksegthxt1evgprg0agwz8g3j-icon-choose-price.full.png",
		content_type: "image/png",
		size: 468795,
		attachable_type: "Helpdesk::Note",
	},
	{
		created_at: "2023-01-13T13:04:01+05:30",
		updated_at: "2023-01-13T13:04:18+05:30",
		name: "Fast.png",
		attachmentUrl:
			"https://website-assets-fw.freshworks.com/attachments/cksfx0eo5021vibg0n897i2jy-80-80.full.png",
		content_type: "image/png",
		size: 468795,
		attachable_type: "Helpdesk::Note",
	},
];

module('Integration | Component | app-components/attachment-carousel', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, { fs: { common: { of: "of" } } });

	hooks.beforeEach(function () {
		this.set('attachments', ATTACHMENTS);
		this.set('showModal', true);
		this.set('closeModal', () => { });
		this.set('currentAttachmentIndex', 0);
	});

	test('it renders', async function (assert) {

		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);
		assert.ok(AttachmentCarouselComponent.isVisible, 'Component rendered without errors');
	});

	test('it displays attachments correctly', async function (assert) {
		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);
		assert.equal(AttachmentCarouselComponent.images.length, 2, 'Two attachments are rendered');
		assert.equal(AttachmentCarouselComponent.images.objectAt(0).src, ATTACHMENTS[0].attachmentUrl, 'First attachment URL is correct');
		assert.equal(AttachmentCarouselComponent.images.objectAt(1).src, ATTACHMENTS[1].attachmentUrl, 'Second attachment URL is correct');
	});

	test('it navigates to the next attachment', async function (assert) {
		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);

		assert.equal(AttachmentCarouselComponent.attachmentCount, '1 of 2', 'The first attachment is being displayed');
		await AttachmentCarouselComponent.nextButton.click();
		assert.equal(AttachmentCarouselComponent.attachmentCount, '2 of 2', 'The second attachment is being displayed');
	});

	test('it navigates to the previous attachment', async function (assert) {
		this.set('currentAttachmentIndex', 1);

		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);

		assert.equal(AttachmentCarouselComponent.attachmentCount, '2 of 2', 'The second attachment is being displayed');
		await AttachmentCarouselComponent.prevButton.click();
		assert.equal(AttachmentCarouselComponent.attachmentCount, '1 of 2', 'The first attachment is being displayed');
	});

	test('it navigates the attachments using keyboard', async function (assert) {
		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);

		assert.equal(AttachmentCarouselComponent.attachmentCount, '1 of 2', 'The first attachment is being displayed');
		await triggerKeyEvent(AttachmentCarouselComponent.scope, 'keydown', TABLE_SHORTCUTS.ARROW_RIGHT);
		assert.equal(AttachmentCarouselComponent.attachmentCount, '2 of 2', 'The second attachment is being displayed');
		await triggerKeyEvent(AttachmentCarouselComponent.scope, 'keydown', TABLE_SHORTCUTS.ARROW_LEFT);
		assert.equal(AttachmentCarouselComponent.attachmentCount, '1 of 2', 'The first attachment is being displayed');
	});

	test('it closes the modal on click of close button', async function (assert) {
		assert.expect(1);

		this.set('closeModal', () => {
			assert.ok(true, 'Modal closed on click of close button');
		});

		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);

		await AttachmentCarouselComponent.closeButton.click();
	});

	test('it closes the modal on Escape key press', async function (assert) {
		assert.expect(1);

		this.set('closeModal', () => {
			assert.ok(true, 'Modal closed on Escape key press');
		});

		await render(hbs`
			<AppComponents::AttachmentCarousel
				@showModal={{this.showModal}}
				@attachments={{this.attachments}}
				@currentAttachmentIndex={{this.currentAttachmentIndex}}
				@closeModal={{this.closeModal}}
			/>
		`);

		await triggerKeyEvent(AttachmentCarouselComponent.scope, 'keydown', TICKET_VIEW.ESCAPE);
	});

});
