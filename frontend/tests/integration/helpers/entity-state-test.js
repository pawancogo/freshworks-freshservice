import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Helper | entity-state', function(hooks) {
	setupRenderingTest(hooks);

	test('it returns resolved state when closed_at is present and status_updated_at > closed_at and resolved_at > closed_at', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { closed_at: 10, status_updated_at: 20, resolved_at: 30 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('resolved_at');
	});

	test('it returns created state when closed_at is present and status_updated_at > closed_at and agent_responded_at is empty', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { closed_at: 10, status_updated_at: 20 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('created_at');
	});

	test('it returns agent responded state when closed_at is present and status_updated_at > closed_at and agent_responded_at is present', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { closed_at: 10, status_updated_at: 20, agent_responded_at: 15 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('agent_responded_at');
	});

	test('it returns closed state when closed_at is present', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { closed_at: 10 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('closed_at');
	});

	test('it returns agent responded state when resolved_at is present and status_updated_at > resolved_at and agent_responded_at is present', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { resolved_at: 10, status_updated_at: 20, agent_responded_at: 15 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('agent_responded_at');
	});

	test('it returns resolved state when resolved_at is present', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { resolved_at: 10 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('resolved_at');
	});

	test('it returns requester responded state when requester_responded_at > agent_responded_at', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { requester_responded_at: 20, agent_responded_at: 10 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('requester_responded_at');
	});

	test('it returns agent responded state when agent_responded_at is present', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { agent_responded_at: 10 } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('agent_responded_at');
	});

	test('it returns created state when none of the other conditions are met', async function(assert) {
		this.set('entityName', 'ticket');
		this.set('entity', { stats: { key: 'value' } });

		await render(hbs`{{get (entity-state this.entityName this.entity) "state"}}`);

		assert.dom(this.element).hasText('created_at');
	});
});
