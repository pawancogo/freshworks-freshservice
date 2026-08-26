import { module, test } from "qunit";
import { hbs } from "ember-cli-htmlbars";
import { setupRenderingTest } from "ember-qunit";
import { render, click } from "@ember/test-helpers";
import { set } from "@ember/object";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module(
	"Integration | Component | Module-tickets/list/bulk-more-button",
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(PLAY_GOD_USER);
			set(this, "store", this.owner.lookup("service:store"));
			this.set("moduleConfig", {"moduleCapitalized": "Ticket", "modulePluralCapitalized": "Tickets"});
		});

		test("Should render Bulk more button Component", async function (assert) {
			let tickets = await this.store.findAll("ticket");

			this.set("newTickets", [tickets]);
			this.set("childReference", () => {});

			await render(hbs`<ModuleTickets::List::BulkMoreButton  @selectedRows={{this.newTickets}}
            @setSpamChildReference = {{this.childReference}}
            @setCloseChildReference = {{this.childReference}}
            @setDeleteChildReference = {{this.childReference}}
						@config = {{this.moduleConfig}}
        />`);

			assert.dom(".bulk-more-wrapper").exists({ count: 1 });
		});

		test("Should Open Bulk more button Dropdown", async function (assert) {
			let tickets = await this.store.findAll("ticket");

			this.set("newTickets", [tickets]);
			this.set("childReference", () => {});

			await render(hbs`<ModuleTickets::List::BulkMoreButton
            @selectedRows={{this.newTickets}}
            @setSpamChildReference = {{this.childReference}}
            @setCloseChildReference = {{this.childReference}}
            @setDeleteChildReference = {{this.childReference}}
						@config = {{this.moduleConfig}}
        />`);

			await click(".bulk-more-trigger");

			assert.dom(".bulk-more-content").exists({ count: 1 });
		});
	}
);
