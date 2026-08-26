import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, find, findAll } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

function createPortals(count) {
  return Array.from({ length: count }, (_, i) => ({
    name: `Portal ${i + 1}`,
    logo: `https://example.com/logo-${i + 1}.png`
  }));
}

module('Integration | Component | module-workspaces/edit/basic-details/portal-container', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  test('it renders portals up to the show count when total portals are within limit', async function(assert) {
    assert.expect(2);
    this.set('workspacePortals', createPortals(2));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    assert.equal(findAll('[data-test-id="portal-tag"]').length, 2, 'Renders all portals when count is within limit');
    assert.notOk(find('[data-test-id="portal-logo-container"]'), 'Does not render more section when portals are within limit');
  });

  test('TC-61803912: it renders exactly PORTAL_SHOW_COUNT portals upfront when total exceeds limit', async function(assert) {
    assert.expect(2);
    this.set('workspacePortals', createPortals(5));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    assert.equal(findAll('[data-test-id="portal-tag"]').length, 3, 'Only first 3 portals are shown upfront');
    assert.ok(find('[data-test-id="portal-logo-container"]'), 'More section is rendered when portals exceed limit');
  });

  test('it shows the remaining portal logos (max 2) in the more section', async function(assert) {
    assert.expect(1);
    this.set('workspacePortals', createPortals(6));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    const moreLogos = findAll('[data-test-id="portal-logo-container"] > .portal-logo');
    assert.equal(moreLogos.length, 3, 'Shows at most 2 logos from the remaining portals & + more section is rendered');
  });

  test('TC-61803913: it lists all remaining portals in the popover tooltip', async function(assert) {
    assert.expect(3);
    this.set('workspacePortals', createPortals(5));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    assert.ok(find('[data-test-id="portal-more-count"]'), 'More count element is rendered as popover target');

    const upfrontCount = findAll('[data-test-id="portal-tag"]').length;
    assert.equal(upfrontCount, 3, 'Only 3 portals shown upfront');

    const moreCountText = find('[data-test-id="portal-more-count"]').textContent.trim();
    assert.ok(moreCountText.includes('"count":2'), 'Remaining 2 portals are listed via the popover tooltip');
  });

  test('TC-61803915: it shows accurate portal mapping count in the more text', async function(assert) {
    assert.expect(2);
    this.set('workspacePortals', createPortals(5));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    let moreCountText = find('[data-test-id="portal-more-count"]').textContent.trim();
    assert.ok(moreCountText.includes('"count":2'), '+X more text shows count of 2 when 5 portals are mapped (5 - 3 shown upfront)');

    this.set('workspacePortals', createPortals(7));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    moreCountText = find('[data-test-id="portal-more-count"]').textContent.trim();
    assert.ok(moreCountText.includes('"count":4'), '+X more text shows count of 4 when 7 portals are mapped (7 - 3 shown upfront)');
  });

  test('it displays portal names in the upfront list', async function(assert) {
    assert.expect(3);
    this.set('workspacePortals', createPortals(3));

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::PortalContainer @workspacePortals={{this.workspacePortals}} />`);

    const portalNames = findAll('[data-test-id="portal-tag"] [data-test-id="portal-name"]');
    assert.equal(portalNames.length, 3, 'All portal names are rendered');
    assert.equal(portalNames[0].textContent.trim(), 'Portal 1', 'First portal name matches');
    assert.equal(portalNames[2].textContent.trim(), 'Portal 3', 'Last portal name matches');
  });
});
