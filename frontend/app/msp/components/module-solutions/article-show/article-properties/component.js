import classic from 'ember-classic-decorator';
import ArticleProperties from 'freshservice/components/module-solutions/article-show/article-properties/component';

@classic
export default class MSPArticleProperties extends ArticleProperties {
	canShowArticleWorkspace = false;
}
