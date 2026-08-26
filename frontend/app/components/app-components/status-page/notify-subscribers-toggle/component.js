import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

/**
 * @description Toggle to control email notification via notify_channels.
 * SwitchWithDescription cannot be used here because notify_channels is an
 * array ([] / [1]), not a boolean — so this component derives the boolean
 * state and handles the array write-back.
 *
 * Models use `@attr('array') notify_channels` with no default; on insert we set
 * `[1]` (notify on) so the attribute is dirty and serializes. Until then,
 * `isEnabled` treats null/undefined like default on for display.
 *
 * When @disabled is true only the switch is non-interactive; a TippyTooltip
 * on a hover overlay explains why (disabled inputs do not receive pointer events).
 *
 * @param model<EmberObject|Model>  model that has a notify_channels array attr
 * @param label<string>             toggle label
 * @param description<string>       sub-title shown below the label
 * @param disabled<boolean>         disables the toggle interaction
 * @param customClass<string>       optional extra class(es) on the root wrapper
 */
export default class NotifySubscribersToggleComponent extends Component {
	@reads('args.model') model;

	@action
	ensureDefaultNotifyChannels() {
		const model = this.model;
		if (!model || model.notify_channels != null) {
			return;
		}
		model.set('notify_channels', [1]);
	}

	// null/undefined => product default on ([1]) until ensureDefaultNotifyChannels runs
	get isEnabled() {
		if (this.args.disabled) {
			return false;
		}
		const raw = this.model?.notify_channels;
		const channels = raw == null ? [1] : raw;
		return channels.length > 0;
	}

	get isToggleDisabled() {
		return !!this.args.disabled;
	}

	@action
	onToggle(value) {
		this.model.set('notify_channels', value ? [1] : []);
	}
}
