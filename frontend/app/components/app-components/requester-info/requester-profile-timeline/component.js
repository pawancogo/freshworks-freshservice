import Component from '@glimmer/component';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { reads } from 'macro-decorators';

/**
 * Hosts RequesterProfileTimeline (React MFE). If React shows "Rendered more hooks than during
 * the previous render", the bug is in the React component: never return before all hooks run
 * (e.g. avoid `if (!requesterId) return null` above useState/useEffect).
 */
export default class RequesterProfileTimelineComponent extends Component {
	@reads('args.requester.id') requesterId;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.requesterProfileTimeline;
	}

	/** Unique mount node per requester so the MFE never reconciles the wrong host element. */
	get timelineDomElementId() {
		return `requester-profile-timeline-${this.requesterId}`;
	}

	get reactComponentProps() {
		return {
			requesterId: this.requesterId,
		};
	}
}
