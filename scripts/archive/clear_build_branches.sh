#!/bin/bash
# Clear branch names matching 'ticket_comp_build_'
git branch | grep "ticket_comp_build_2021" | xargs git branch -D