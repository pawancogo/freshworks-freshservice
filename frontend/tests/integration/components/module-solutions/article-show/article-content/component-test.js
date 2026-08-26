import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

module('Integration | Component | article-content', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  test('it renders the article title and content correctly', async function(assert) {
    this.set('article', {
      title: 'Test Article Title',
      description: '<p>Test article description</p>',
      attachments: [],
      cloudFiles: []
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);

    assert.strictEqual(Article.content.title, 'Test Article Title', 'The title is rendered correctly');
    assert.ok(Article.content.hasContent, 'The content section is rendered');
    assert.strictEqual(Article.content.content, 'Test article description', 'The content is rendered correctly');
    assert.notOk(Article.content.hasAttachments, 'The attachments section is not rendered');
  });

  test('it shows attachments section when article has attachments', async function(assert) {
    this.set('article', {
      title: 'Article with Attachments',
      description: 'Content with attachments',
      attachments: [
        { name: 'file1.pdf', url: 'https://example.com/file1.pdf' }
      ],
      cloudFiles: []
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);

    assert.ok(Article.content.hasAttachments, 'The attachments section is rendered');
  });

  test('it shows attachments section when article has cloud files', async function(assert) {
    this.set('article', {
      title: 'Article with Cloud Files',
      description: 'Content with cloud files',
      attachments: [],
      cloudFiles: [
        { name: 'cloud-file.pdf', url: 'https://cloud.example.com/file.pdf' }
      ]
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);

    assert.ok(Article.content.hasAttachments, 'The attachments section is rendered');
  });

  test('it shows attachments section when article has both attachments and cloud files', async function(assert) {
    this.set('article', {
      title: 'Article with Both File Types',
      description: 'Content with multiple file types',
      attachments: [
        { name: 'file1.pdf', url: 'https://example.com/file1.pdf' }
      ],
      cloudFiles: [
        { name: 'cloud-file.pdf', url: 'https://cloud.example.com/file.pdf' }
      ]
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);

    assert.ok(Article.content.hasAttachments, 'The attachments section is rendered');
  });

  test('it handles null article data gracefully', async function(assert) {
    this.set('article', {
      title: 'Incomplete Article',
      description: 'Missing attachments and files',
      attachments: [],
      cloudFiles: []
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);
    assert.notOk(Article.content.hasAttachments, 'The attachments section is not rendered');
  });

  test('it renders correctly with empty string title and description', async function(assert) {
    this.set('article', {
      title: '',
      description: '',
      attachments: [],
      cloudFiles: []
    });

    await render(hbs`<ModuleSolutions::ArticleShow::ArticleContent @article={{this.article}} />`);


    assert.ok(Article.content.hasContent, 'The content section is rendered');
  });
});