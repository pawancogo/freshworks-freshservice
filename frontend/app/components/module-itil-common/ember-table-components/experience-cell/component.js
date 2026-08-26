import Component from '@glimmer/component';

const XLA_SCORE_LEVEL_BADGE = {
	poor: 'ember-badge-error',
	average: 'ember-badge-warning',
	good: 'ember-badge-info',
	excellent: 'ember-badge-success',
};

export default class ModuleItilCommonEmberTableComponentsExperienceCellComponent extends Component {
	get score() {
		return this.args.row?.xla?.score || '-';
	}

	get qualityCellClass() {
		const level = this.args.row?.xla?.score_level || '';
		return level ? `ember-badge ${XLA_SCORE_LEVEL_BADGE[level]}` : '';
	}
}