import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";

import VIEW_ADD_INTEGRATIONS from 'freshservice/tests/pages/components/module-ams/add-integrations';

module("Integration | Component | module-ams | list | add-integrations", function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	test("should render add integration card", async function(assert){
			await render(hbs `<ModuleAms::List::AddIntegrations/>`);

			assert.equal(VIEW_ADD_INTEGRATIONS.titleText, this.intl.t('fs.ams.list.add_integrations.title'), "Add monitoring tool title rendered properly");
			assert.equal(VIEW_ADD_INTEGRATIONS.subtitleText, this.intl.t('fs.ams.list.add_integrations.subtitle'), "Add monitoring tool subtitle rendered properly");
			assert.equal(VIEW_ADD_INTEGRATIONS.linkText, this.intl.t('fs.ams.list.add_integrations.link_text'), "Add monitoring tool link rendered properly");
			assert.equal(VIEW_ADD_INTEGRATIONS.externalLinkText, this.intl.t('fs.ams.list.add_integrations.external_link_text'), "Add monitoring tool external link rendered properly");

	});
});
