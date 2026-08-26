import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module('Integration | Component | module-itil-common/ember-table-components/requester-cell', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
    this.server.loadFixtures('locations');
    this.server.loadFixtures('requesters');
  });

  test('Should not render requester cell', async function(assert) {
    stubCurrentUser({ isAdmin: true, privileges: ['view_contacts'] });

    setProperties(this, {
      row: {},
      column: { name: 'requester' },
      field: 'requester',
      fieldId: 'requesterId',
      isRawObject: false
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell 
      @row={{this.row}} 
      @column={{this.column}} 
      @field={{this.field}} 
      @fieldId={{this.fieldId}} 
      @isRawObject={{this.isRawObject}} 
      @options={{hash module='ticket'}}
    />`);

    assert.ok(TableCells.requesterCard.isEmpty, 'Requester card is not rendered');
  })

  test('Should render requester cell', async function(assert) {
    stubCurrentUser({ isAdmin: true, privileges: ['view_contacts'] });

    setProperties(this, {
      container: '',
      field: 'requester',
      fieldId: 'requesterId',
      row: await this.store.findRecord('ticket', 12),
      column: {name: 'requester'},
      isRawObject: false,
      hasHoverTarget: false,
      renderLazyElement: true
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell 
      @container      = {{this.container}} 
      @field          = {{this.field}} 
      @fieldId        = {{this.fieldId}} 
      @row            = {{this.row}} 
      @column         = {{this.column}} 
      @isRawObject    = {{this.isRawObject}} 
      @hasHoverTarget = {{this.hasHoverTarget}} 
      @options		    = {{hash module='ticket'}}
    />`);

    await TableCells.requesterCard.openCard();
    assert.ok(TableCells.requesterCard.exists);
    assert.ok(TableCells.requesterCard.contentExists);
    await TableCells.requesterCard.closeCard();
  });

  test('MSP_ENV: Should not render requester cell when no workspace data available', async function(assert) {
    assert.expect(1);
    stubCurrentUser({ isAdmin: true, privileges: ['view_contacts'] });

    setProperties(this, {
      row: {},
      column: { name: 'requester' },
      field: 'requester',
      fieldId: 'requesterId',
      isRawObject: false
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell 
      @row={{this.row}} 
      @column={{this.column}} 
      @field={{this.field}} 
      @fieldId={{this.fieldId}} 
      @isRawObject={{this.isRawObject}} 
      @options={{hash module='ticket'}}
    />`);

    assert.ok(TableCells.requesterCard.isEmpty, 'MSP requester card is not rendered without workspace data');
  });

  test('MSP_ENV: Should render requester cell with workspace-specific functionality', async function(assert) {
    assert.expect(3);

    stubCurrentUser({ isAdmin: true, privileges: ['view_contacts'] });

    const ticket = await this.store.findRecord('ticket', 44);
		const requester = await this.store.peekRecord('requester', ticket.requesterId);
		requester.set('locationId', {
			id: 1,
			name: 'America',
			locationPath: 'America'
		});

    setProperties(this, {
      container: '',
      field: 'requester',
      fieldId: 'requesterId',
      row: ticket,
      column: {name: 'requester'},
      isRawObject: false,
      hasHoverTarget: false,
      renderLazyElement: true
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell 
      @container      = {{this.container}} 
      @field          = {{this.field}} 
      @fieldId        = {{this.fieldId}} 
      @row            = {{this.row}} 
      @column         = {{this.column}} 
      @isRawObject    = {{this.isRawObject}} 
      @hasHoverTarget = {{this.hasHoverTarget}} 
      @options        = {{hash module='ticket'}}
    />`);

    await TableCells.requesterCard.openCard();

    assert.ok(TableCells.requesterCard.exists, 'MSP requester card renders successfully');
    assert.ok(TableCells.requesterCard.contentExists, 'MSP requester card content exists');
    assert.equal(TableCells.requesterCard.locationPath, 'America', 'MSP requester card location value is correct');
  });

  test('MSP_ENV: Should render requester cell in conversation action case', async function(assert) {
    assert.expect(3);

    stubCurrentUser({ isAdmin: true, privileges: ['view_contacts'] });

    const ticket = await this.store.findRecord('ticket', 44);
		const requester = await this.store.peekRecord('requester', ticket.requesterId);
		requester.set('locationId', 1);

    setProperties(this, {
      container: '',
      field: 'requester',
      fieldId: 'requesterId',
      row: ticket,
      column: {name: 'requester'},
      isRawObject: false,
      hasHoverTarget: false,
      renderLazyElement: true
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::RequesterCell 
      @container      = {{this.container}} 
      @field          = {{this.field}} 
      @fieldId        = {{this.fieldId}} 
      @row            = {{this.row}} 
      @column         = {{this.column}} 
      @isRawObject    = {{this.isRawObject}} 
      @hasHoverTarget = {{this.hasHoverTarget}} 
      @options        = {{hash module='ticket'}}
    />`);

    await TableCells.requesterCard.openCard();

    assert.ok(TableCells.requesterCard.exists, 'MSP requester card renders successfully');
    assert.ok(TableCells.requesterCard.contentExists, 'MSP requester card content exists');
    assert.equal(TableCells.requesterCard.locationPath, 'America', 'MSP requester card location value is correct');
  });
});
