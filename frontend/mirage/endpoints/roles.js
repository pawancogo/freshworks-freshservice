import DKIM_CONFIGS_FIXTURES from 'freshservice/mirage/fixtures/dkim-configs';

export const RECORDS = {
  dkim_record: {
    type: 'CNAME',
    host: 'fs_domainkey.fs.com',
    value: 'w16.domainkey.email-stag.com',
    verified: false,
  },
  spfmx_record: {
    type: 'CNAME',
    host: 'fs1_domainkey.fs.com',
    value: 'spfmx.domainkey.email-stag.com',
    verified: false,
  },
};

export default function roleRoutes(server) {
  server.get('/api/_/roles', (schema, request) => {
    const pageNo = request.queryParams.page;
    const perPage = request.queryParams.per_page;
    const from = perPage * (pageNo - 1);
    const to = perPage * (pageNo);

    return {
      roles: schema.db.roles.slice(from, to),
      meta: { used_co_pilot_count: 1, co_pilot_lic_count: 10 }
    }
  });

  server.get('/api/_/roles/:id', (schema, request) => ({
    role: schema.db.roles.find(request.params.id)
  }));

  server.get('/api/_/roles/:id/agents', (schema, request) => {
    if (request.queryParams.page > 1) {
      return { users: [] }
    }
    return {
      users: [{
        id: 1000821260,
        name: 'Fs Ur'
      }]
    }
  });

  server.delete('/api/_/roles/:id', {}, 200);

  server.get('/api/_/dkim-configs/:id', (schema, request) => {
    const baseConfig = DKIM_CONFIGS_FIXTURES.find(({ id }) => id === +request.params.id);
    return {
      dkim_config: {
        ...baseConfig,
        dkim_config: {
          dkim: [{
            ...RECORDS.dkim_record,
            verified: baseConfig.status === 2
          }],
          spfmx: {
            ...RECORDS.spfmx_record,
            verified: baseConfig.status === 2
          },
        },
      }
    }
  });

  server.post('/api/_/dkim-configs', (schema, request) => {
    const baseConfig = DKIM_CONFIGS_FIXTURES.find(({ id }) => id === +JSON.parse(request.requestBody).id);
    return {
      dkim_config: {
        ...baseConfig,
        status: 2,
        dkim_config: {
          dkim: [{
            ...RECORDS.dkim_record,
            verified: true,
          }],
          spfmx: {
            ...RECORDS.spfmx_record,
            verified: true,
          },
        },
      }
    }
  });

  server.put('/api/_/dkim-configs/:id/verify', (schema, request) => {
    const baseConfig = DKIM_CONFIGS_FIXTURES.find(({ id }) => id === +request.params.id);
    return {
      ...baseConfig,
      status: 2,
      dkim_config: {
        dkim: [{
          ...RECORDS.dkim_record,
          verified: true,
        }],
        spfmx: {
          ...RECORDS.spfmx_record,
          verified: true,
        },
      },
    }
  });
}
