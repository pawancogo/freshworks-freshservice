import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";

import VIEW_ENABLE_AMS from 'freshservice/tests/pages/components/module-ams/enable-ams';

module("Integration | Component | module-ams | list | enable-ams", function(hooks){
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	test("should render enable ams card", async function(assert){
			await render(hbs `<ModuleAms::List::EnableAms/>`);

			assert.equal(VIEW_ENABLE_AMS.titleText, this.intl.t('fs.ams.list.enable_ams.title'), "Enable ams title rendered properly");
			assert.equal(VIEW_ENABLE_AMS.subtitleText, this.intl.t('fs.ams.list.enable_ams.subtitle'), "Enable ams subtitle rendered properly");
			assert.equal(VIEW_ENABLE_AMS.buttonText, this.intl.t('fs.ams.list.enable_ams.button_text'), "Enable ams button rendered properly");
			assert.equal(VIEW_ENABLE_AMS.externalLinkText, this.intl.t('fs.ams.list.enable_ams.external_link_text'), "Enable ams external link rendered properly");

	});
});
