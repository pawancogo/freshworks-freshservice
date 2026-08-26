import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
  name() {
    return faker.random.word();
  },
  description() {
    return faker.lorem.sentence();
  },
  logo() {
    return faker.image.imageUrl();
  },
  main_portal: false,
  portal_designer: false,
  portal_url() {
    return faker.internet.url();
  },
  workspaces() {
    return [];
  },
  workspaces_count() {
    return this.workspaces.length;
  },

  withMainPortal: trait({
    main_portal: true
  }),

  withPortalDesigner: trait({
    portal_designer: true
  }),

  withWorkspaces: trait({
    afterCreate(portal) {
      let workspaces = [{
        id: 1,
        name: faker.name.firstName()
      }];
      portal.update({ workspaces, workspaces_count: 33 });
    },
  }),
});