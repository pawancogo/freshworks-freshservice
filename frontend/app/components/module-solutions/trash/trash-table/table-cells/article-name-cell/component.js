import Component from '@glimmer/component';

export default class ArticleNameCellComponent extends Component {

    get row() {
		return this.args.row;
	}

	get isExternalArticle() {
		return Boolean(this.row?.url);
	}
}
