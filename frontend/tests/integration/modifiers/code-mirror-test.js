import { module, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { dynamicImportMirror } from 'freshservice/utils/portal-designer';

module('Integration | Modifier | code-mirror', function(hooks) {
  setupRenderingTest(hooks);
	hooks.beforeEach(async function () {
		this.set('value', '<div>test</div>');
		this.set('fullscreen', false);
		this.set('selectedPlaceholder', '');
		this.set('onUpdate', ()=>{}); //do nothing
    this.set('toggleFullScreen', ()=>{}); //do nothing
    this.set('mode', {name: 'Handlebars', base:'text/html'});
		await dynamicImportMirror();
  })

  skip('it renders', async function(assert) {
    await render(hbs`<div {{code-mirror
			value	= this.value
			fullScreen = this.fullScreen
			selectedPlaceholder = this.selectedPlaceholder
			onUpdate = this.onUpdate
			toggleFullScreen = this.toggleFullScreen
			mode = this.mode
		}}></div>`);

    assert.ok(this.element.getElementsByClassName('CodeMirror'), 'Code Mirror initiated' );
		assert.equal(this.element.getElementsByClassName('CodeMirror-line')[0].innerText, '<div>test</div>', 'Contains eidtor value');
		this.set('fullScreen', true);
		assert.ok(this.element.querySelector('.CodeMirror.CodeMirror-fullscreen'), 'toggled fullscreen');

  });
});
