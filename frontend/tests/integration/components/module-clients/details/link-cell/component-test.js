import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module(
	'Integration | Component | module-clients | details | link-cell',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);

		test('MSP_ENV: it renders', async function (assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
			<ModuleClients::Details::LinkCell
        @options={{this.options}}
        @row={{this.row}}
      />`);
			assert.dom('.cell-link').exists('link text exists');
			assert.dom('.primary-badge').exists('primary badge is shown');
			assert
				.dom('.ember-tooltip-target')
				.exists('tooltip is allowed and is present for location module');

			this.set('options', {
				module: 'department',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
			<ModuleClients::Details::LinkCell
        @options={{this.options}}
        @row={{this.row}}
      />`);

			assert
				.dom('ember-tooltip-target')
				.doesNotExist(
					'tootltip is not allowed for any module other than location'
				);
		});

		/**
		 * On hover of the link cell, the popover component will appear and display additional information.
		 */
		test('it shows popover on hover', async function (assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<ModuleClients::Details::LinkCell
					@options={{this.options}}
					@row={{this.row}}
				/>
			`);

			assert.dom('.cell-link').exists('link text exists');

			// Simulate mouseover event
			const linkCell = document.querySelector('.cell-link');
			linkCell.dispatchEvent(new Event('mouseenter'));
			// delay to allow popover to render
			await new Promise((resolve) => setTimeout(resolve, 550));
			assert
				.dom('.link-cell-card-content')
				.exists('popover is shown on hover');

		});

		test('it does not shows popover while passing over', async function (assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<ModuleClients::Details::LinkCell
					@options={{this.options}}
					@row={{this.row}}
				/>
			`);

			assert.dom('.cell-link').exists('link text exists');

			// Simulate mouseover event
			const linkCell = document.querySelector('.cell-link');
			linkCell.dispatchEvent(new Event('mouseenter'));
			
			await new Promise((resolve) => setTimeout(resolve, 50));

			linkCell.dispatchEvent(new Event('mouseleave'));
			// delay to allow popover to render
			await new Promise((resolve) => setTimeout(resolve, 50));
			assert
				.dom('.link-cell-card-content')
				.doesNotExist('popover is not shown while passing over');

		});

		test('setCardPosition returns false, if there is no mouseEvent', async function (assert) {
			let expectedRetValue = this.owner.factoryFor('component:module-clients/details/link-cell').class.prototype.setCardPosition({});
			assert.notOk(expectedRetValue, 'setCardPosition returns false when there is no mouseEvent');

		});

		test('it sets card position correctly when there is enough space below', async function(assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<div style="position: relative;">
					<ModuleClients::Details::LinkCell
						@options={{this.options}}
						@row={{this.row}}
					/>
				</div>
			`);

			const linkCell = document.querySelector('.cell-link');

			// Dispatch mouseenter event with a mock event
			const mockEvent = new MouseEvent('mouseenter', {
				bubbles: false,
				cancelable: true,
				clientX: 100,
				clientY: 100,
			  });
			  
			linkCell.dispatchEvent(mockEvent);

			await new Promise((resolve) => setTimeout(resolve, 550));
			
			let tooltip = document.querySelector('.link-cell-card-content')			
			assert.strictEqual(
				tooltip.style.left,
				'115px',
				'Left position is set correctly when there is enough space'
			);
			assert.strictEqual(
				tooltip.style.right,
				'auto',
				'Right position is set correctly when there is enough space'
			);

			let triggerRects = linkCell.getBoundingClientRect();

			let top = triggerRects.y + triggerRects.height + 'px';

			assert.strictEqual(
				tooltip.style.top,
				top,
				'Top position is set correctly when there is enough space'
			);
		});

		test('it sets card position correctly when there is no enough space horizontally', async function(assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<div style="position: absolute; right: 0; top: 0;">
					<ModuleClients::Details::LinkCell
						@options={{this.options}}
						@row={{this.row}}
					/>
				</div>
			`);

			const linkCell = document.querySelector('.cell-link');
			let lintCellRects = linkCell.getBoundingClientRect()

			// Dispatch mouseenter event with a mock event
			const mockEvent = new MouseEvent('mouseenter', {
				bubbles: false,
				cancelable: true,
				clientX: lintCellRects.x + lintCellRects.width - 30,
				clientY: 100,
			  });
			  
			linkCell.dispatchEvent(mockEvent);

			await new Promise((resolve) => setTimeout(resolve, 550));
			
			let tooltip = document.querySelector('.link-cell-card-content');
			assert.strictEqual(
				tooltip.style.left,
				'auto',
				'Left position is set correctly when there is no enough space horizontally'
			);
			assert.strictEqual(
				tooltip.style.right,
				'15px',
				'Right position is set correctly when there is no enough space horizontally'
			);
		});

		test('it sets card position correctly when there is no enough space vertically', async function(assert) {
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<div style="position: absolute; left: 0; top: auto; bottom: 0;">
					<ModuleClients::Details::LinkCell
						@options={{this.options}}
						@row={{this.row}}
					/>
				</div>
			`);

			const linkCell = document.querySelector('.cell-link');

			// Dispatch mouseenter event with a mock event
			const mockEvent = new MouseEvent('mouseenter', {
				bubbles: false,
				cancelable: true,
				clientX: 100,
				clientY: 100,
			  });
			  
			linkCell.dispatchEvent(mockEvent);

			await new Promise((resolve) => setTimeout(resolve, 550));
			
			let tooltip = document.querySelector('.link-cell-card-content');

			let triggerRects = linkCell.getBoundingClientRect();
			let contentRects = tooltip.getBoundingClientRect();
			let expectedTop = triggerRects.y - contentRects.height + 'px';

			assert.strictEqual(
				tooltip.style.top,
				expectedTop,
				'Top position is set correctly when there is no enough space vertically'
			);
		});

		test('In RTL, it sets card position correctly', async function(assert) {
			stubCurrentUser({ isRtl: true });
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<div style="position: absolute; right: 0; top: 0; direction: rtl;">
					<ModuleClients::Details::LinkCell
						@options={{this.options}}
						@row={{this.row}}
					/>
				</div>
			`);

			const linkCell = document.querySelector('.cell-link');
			let lintCellRects = linkCell.getBoundingClientRect()

			// Dispatch mouseenter event with a mock event
			const mockEvent = new MouseEvent('mouseenter', {
				bubbles: false,
				cancelable: true,
				clientX: lintCellRects.x + lintCellRects.width,
				clientY: lintCellRects.y
			  });
			  
			linkCell.dispatchEvent(mockEvent);

			await new Promise((resolve) => setTimeout(resolve, 550));
			
			let tooltip = document.querySelector('.link-cell-card-content');
			assert.strictEqual(
				tooltip.style.left,
				'auto',
				'In RTL, Left position is set correctly when there is enough space below'
			);

			let expectedRight = window.innerWidth - lintCellRects.x - lintCellRects.width + 15 + 'px';

			assert.strictEqual(
				tooltip.style.right,
				expectedRight,
				'In RTL, Right position is set correctly when there is enough space below'
			);

			stubCurrentUser({ isRtl: false });
		});

		test('In RTL, it sets card position correctly when there is no enough space horizontally', async function(assert) {
			stubCurrentUser({ isRtl: true });
			this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St' });
			this.set('options', {
				module: 'location',
				config: {
					clientModel: {
						primaryLocationId: 1,
					},
				},
			});

			await render(hbs`
				<div style="position: absolute; left: 0; top: 0;">
					<ModuleClients::Details::LinkCell
						@options={{this.options}}
						@row={{this.row}}
					/>
				</div>
			`);

			const linkCell = document.querySelector('.cell-link');

			// Dispatch mouseenter event with a mock event
			const mockEvent = new MouseEvent('mouseenter', {
				bubbles: false,
				cancelable: true,
				clientX: 100,
				clientY: 100,
			  });
			  
			linkCell.dispatchEvent(mockEvent);

			await new Promise((resolve) => setTimeout(resolve, 550));
			
			let tooltip = document.querySelector('.link-cell-card-content');
			assert.strictEqual(
				tooltip.style.left,
				'15px',
				'Left position is set correctly when there is no enough space horizontally'
			);
			assert.strictEqual(
				tooltip.style.right,
				'auto',
				'Right position is set correctly when there is no enough space horizontally'
			);
			stubCurrentUser({ isRtl: false });
		});
	}
);
