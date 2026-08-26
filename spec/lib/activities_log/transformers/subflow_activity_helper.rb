# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module SubflowActivityHelper
      def linear_multi_subflow_activity
        {
          'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
          'timestamp' => 1754833215556,
          'content' => {
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                '90003' => { '90003_1754833214_ad16c930' => 0 },
                '90004' => { '90004_1754833214_c0136463' => 2 },
                'status' => { 'id' => '3', 'name' => 'Pending' }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90003_1754833214_ad16c930',
                  'hidden_event_response' => 'Web Request Response',
                  'changes' => {
                    'add_tag' => ['test'],
                    'source' => { 'id' => '5', 'name' => 'Feedback Widget' }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151707,
                    'workflow_name' => 'Multi HE SF',
                    'workspace_id' => 2
                  }
                },
                {
                  'execution_id' => '90004_1754833214_c0136463',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'add_note' => [{ 'private' => 0, 'to_emails' => [] }],
                    'expression' => [{ 'node_name' => '2==2', 'status' => true }]
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151709,
                    'workflow_name' => 'Simple SF 2',
                    'workspace_id' => 2
                  }
                }
              ],
              'id' => 151713,
              'properties' => { 'current_event_name' => 'Ticket is raised ' },
              'workspace_id' => 2
            }
          }
        }
      end

      def task_payload_with_input_mismatch
        {
          'actor' => {
            'id' => 0,
            'name' => 'Task Workflow',
            'type' => 18
          },
          'timestamp' => 1755586068626,
          'object' => {
            'type' => 'ticket',
            'id' => 62
          },
          'account_id' => '1160006480',
          'content' => {
            'actor_name' => 'Task Workflow',
            'system_changes' => {
              'name' => 'legacy check',
              'changes' => {
                'update_task' => {
                  '90001' => {
                    '90001_1755586068_fbf59bb8' => 0
                  },
                  'properties' => {
                    'title' => 'task',
                    'display_id' => 'TSK-23'
                  }
                }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90001_1755586068_fbf59bb8',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'update_task' => {
                      'subflow_data_mismatch' => {
                        'args' => {
                          'type' => 'input',
                          'expected' => 'Boolean',
                          'result' => 'String',
                          'key' => 'boolean'
                        }
                      },
                      'properties' => {
                        'title' => 'task',
                        'display_id' => 'TSK-23'
                      }
                    }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 154405,
                    'workflow_name' => 'Web',
                    'workspace_id' => 2,
                    'execution_id' => '90001_1755586068_fbf59bb8'
                  }
                }
              ],
              'id' => 154406,
              'properties' => {
                'current_event_name' => 'Task is created '
              },
              'workspace_id' => 2
            }
          },
          'action' => 'ticket_update'
        }
      end

      def payload_with_input_mismatch
        {
          'actor' => {
            'id' => 0,
            'name' => 'Change Workflow',
            'type' => 16
          },
          'timestamp' => 1_755_588_173_214,
          'object' => {
            'type' => 'change',
            'id' => 1
          },
          'account_id' => '1160006480',
          'content' => {
            'changes' => {},
            'actor_name' => 'Change Workflow',
            'system_changes' => {
              'name' => 'CWF',
              'changes' => {
                '90001' => {
                  '90001_1755588173_9bd6acfd' => 0
                }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90001_1755588173_9bd6acfd',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'subflow_data_mismatch' => {
                      'args' => {
                        'type' => 'input',
                        'expected' => 'Boolean',
                        'result' => 'String',
                        'key' => 'boolean'
                      }
                    }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 154_724,
                    'workflow_name' => 'Data mismatch',
                    'workspace_id' => 2,
                    'execution_id' => '90001_1755588173_9bd6acfd'
                  }
                }
              ],
              'id' => 151_126,
              'properties' => {
                'current_event_name' => 'Change is created '
              },
              'workspace_id' => 2
            }
          },
          'action' => 'change_update'
        }
      end

      def waiting_events_subflow_activity
        {
          'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
          'timestamp' => 1754833214266,
          'content' => {
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                '90003' => { '90003_1754833214_9f117c3b' => 0 }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90003_1754833214_9f117c3b',
                  'hidden_event_response' => 'Web Request Response',
                  'changes' => {
                    'expression' => [{ 'node_name' => '2==2', 'status' => true }],
                    'webrequest' => { 'node_name' => 'Copy of W1', 'status' => true }
                  },
                  'waiting_event_names' => ['Web Request Response'],
                  'subflow_info' => {
                    'workflow_id' => 151707,
                    'workflow_name' => 'Multi HE SF',
                    'workspace_id' => 2
                  }
                }
              ],
              'id' => 151713,
              'properties' => { 'current_event_name' => 'Ticket is raised ' },
              'workspace_id' => 2
            }
          }
        }
      end

      def data_mismatch_subflow_activity
        {
          'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
          'timestamp' => 1754833215556,
          'content' => {
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                'expression' => [{ 'node_name' => '9==10 (Workflow)', 'status' => true }],
                '90005' => { '90005_1754833215_a7a18cfc' => 1 }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90005_1754833215_a7a18cfc',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'subflow_data_mismatch' => {
                      'args' => {
                        'type' => 'input',
                        'expected' => 'Boolean',
                        'result' => 'String',
                        'key' => 'boolean'
                      }
                    }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151714,
                    'workflow_name' => 'Invalid placeholder',
                    'workspace_id' => 2
                  }
                }
              ],
              'id' => 151713,
              'properties' => { 'current_event_name' => 'Ticket is raised ' },
              'workspace_id' => 2
            }
          }
        }
      end

      def complex_multi_subflow_activity
        {
          'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
          'timestamp' => 1754833215556,
          'content' => {
            'changes' => {
              'sla_paused' => ['*', true],
              'status_name' => %w[Open Pending],
              'source' => [2, 5],
              'tags' => { 'added' => ['test'] },
              'source_name' => ['Portal', 'Feedback Widget'],
              'status' => [2, 3]
            },
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                '90005' => { '90005_1754833215_a7a18cfc' => 4 },
                '90004' => { '90004_1754833214_c0136463' => 2 },
                '90003' => { '90003_1754833214_ad16c930' => 0 },
                'expression' => [{ 'node_name' => '9==10 (Workflow)', 'status' => true }],
                'status' => { 'id' => '3', 'name' => 'Pending' }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90003_1754833214_ad16c930',
                  'hidden_event_response' => 'Web Request Response',
                  'changes' => {
                    'add_tag' => ['test'],
                    'source' => { 'id' => '5', 'name' => 'Feedback Widget' }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151707,
                    'workflow_name' => 'Multi HE SF',
                    'workspace_id' => 2
                  }
                },
                {
                  'execution_id' => '90004_1754833214_c0136463',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'add_note' => [{ 'private' => 0, 'to_emails' => [] }],
                    'expression' => [{ 'node_name' => '2==2', 'status' => true }]
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151709,
                    'workflow_name' => 'Simple SF 2',
                    'workspace_id' => 2
                  }
                },
                {
                  'execution_id' => '90005_1754833215_a7a18cfc',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'subflow_data_mismatch' => {
                      'args' => {
                        'type' => 'input',
                        'expected' => 'Boolean',
                        'result' => 'String',
                        'key' => 'boolean'
                      }
                    }
                  },
                  'waiting_event_names' => nil,
                  'subflow_info' => {
                    'workflow_id' => 151714,
                    'workflow_name' => 'Invalid placeholder',
                    'workspace_id' => 2
                  }
                }
              ],
              'id' => 151713,
              'properties' => { 'current_event_name' => 'Ticket is raised ' },
              'workspace_id' => 2
            }
          }
        }
      end

      def single_subflow_activity
        {
          'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
          'timestamp' => 1754833153917,
          'content' => {
            'changes' => {
              'type_name' => ['Service Request', 'Incident']
            },
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                'add_note' => [{ 'private' => 0, 'to_emails' => [] }],
                '90003' => { '90003_1754833153_2b6c8790' => 1 }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90003_1754833153_2b6c8790',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'ticket_type' => 'Incident',
                    'webrequest' => { 'node_name' => 'W1', 'status' => true }
                  },
                  'waiting_event_names' => ['Web Request Response'],
                  'subflow_info' => {
                    'workflow_id' => 151707,
                    'workflow_name' => 'Multi HE SF',
                    'workspace_id' => 2
                  }
                }
              ],
              'id' => 151713,
              'properties' => { 'current_event_name' => 'Ticket is raised ' },
              'workspace_id' => 2
            }
          }
        }
      end
    end
  end
end
