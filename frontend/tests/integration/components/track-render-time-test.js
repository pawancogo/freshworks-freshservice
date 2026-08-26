import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | track-render-time', function(hooks) {
    setupRenderingTest(hooks);
		setupMirage(hooks);
    setupSinonSandbox(hooks);

    // Before each test, backup the original RUMMetricsTimer
    // and restore it after the test
    hooks.beforeEach(function () {
        const sinon = getSinonContext();
        set(this, 'sinon', sinon);
        this.originalRUMMetricsTimer = window.RUMMetricsTimer;
    });
    hooks.afterEach(function() {
        // Restore the original RUMMetricsTimer
        window.RUMMetricsTimer = this.originalRUMMetricsTimer;
    });

    test('MSP_ENV: it tracks render time with proper event name', async function(assert) {
        assert.expect(2);
        let expectedEventName = 'COMP_PAINT_#client_details_departments_tab_render_time';

        // Stub RUMMetricsTimer methods
        window.RUMMetricsTimer = {
            start: this.sinon.spy(),
            stop: this.sinon.spy()
        };

        // Render the component
        await render(hbs`
            <div>
                <div id="rigth-quick-actions"></div>
                <ModuleClients::Details::Departments @selectedItem={{9085}}/>
            </div>`
        );

        assert.ok(window.RUMMetricsTimer.start.calledOnceWith(expectedEventName), 'start called with correct event name');
        assert.ok(window.RUMMetricsTimer.stop.calledOnceWith(expectedEventName), 'stop called with correct event name');
    });
});