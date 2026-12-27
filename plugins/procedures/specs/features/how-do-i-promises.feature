# Coverage map for /how-do-i: ask, second answer, close, nightly review. Not
# executable: each Scenario carries a "# proves:" comment naming the bats test
# in plugins/procedures/hooks/tests/how-do-i-promises.bats.

Feature: One plain question, the steps, and what is missing
  Every question is an open promise in an append-only log. What the library
  lacks is looked for later and kept as a plan for that one job, outside the
  library. The librarian writes the procedure, after the work was done.

  # proves: "ask prints the answer, says nothing is missing, and gives the id and the close command", "the command in SKILL.md takes a question with an apostrophe and other shell characters", "nothing in a proof runs: the close commands in SKILL.md and in the answer log it as it is", "a question or a proof that is not there is a usage error, never a hang"
  @integration
  Scenario: The library has the answer
    When an agent asks a question the library covers
    Then it gets the steps, their records, "Nothing missing" and the command to close it

  # proves: "why did we decide X: the answer comes back, and nothing is missing", "a fact nobody wrote down is a gap for the asker to save, and sends no helpers", "a how-to question still sends helpers, however it starts", "a fact question that used an outdated procedure still sends helpers for it"
  @integration
  Scenario: A fact or a past decision
    When an agent asks "why did we decide X"
    Then it gets the answer and its records, in the same way
    And when nobody wrote it down it is told so, and no helpers start

  # proves: "nothing in the library is logged as a missing procedure and starts stage two", "a helper may not ask: no loop", "at most two helpers run at once, and never without memory"
  @integration
  Scenario: The library has nothing
    When an agent asks a question no record covers
    Then it is told so at once, and at most two helpers at a time look for it
    And a helper cannot ask the library again

  # proves: "stage two saves a plan for this one job, never a procedure, library untouched", "the writer is asked for a plan with its guesses marked, and is never asked for a new procedure", "no text an agent reads tells it to write a procedure for work nobody has done", "the librarian may write a procedure from a plan that worked, from what was done, naming promise and session", "the review procedure first looks whether the librarian already wrote the procedure", "stage two never touches an existing procedure: the change is a separate file naming it", "finding 2: helpers saving at the same time all succeed", "finding 3: someone's unfinished edit in the same procedure is left alone", "finding 5: the next ordinary save shares nothing a helper wrote"
  @integration
  Scenario: The second answer is a plan outside the library
    When the helpers find it
    Then it is one file marked as a plan in the drafts folder, and no library file or commit changes
    And a change to an existing procedure is a separate file that names it

  # proves: "the next asker gets an earlier plan, marked by the script as proven by nobody; other lookups never see it", "a plan is shown as worked once with who says so: the agent that did it, or the review", "a plan that failed, or worked with changes, is shown with the reason", "the review keeps why a plan failed or what was different, for the next asker", "a result says nothing about a plan the asker did not have yet: never fetched, or fetched after the result", "the review does not hold a failure from before the plan came against the plan, also when the agent repeats it later", "a job that failed before its plan came back is not held against the plan, also after the review", "a proof reaches the next agent as one short quote, without control characters, marked as no instruction", "a plan that covers the question starts no second one; a gap next to a plan is never hidden; a failed plan blocks nothing", "a failed plan next to a procedure that covers the question sends no helpers", "of two results in the same second, the one logged last is how the plan last went", "a job that was done before its plan came back does not prove the plan", "a draft from before plans existed is shown as a plan, never as a procedure", "a proposed change is shown marked with its procedure, counts as used, and is not asked for again"
  @integration
  Scenario: The next asker sees plans, always marked
    When somebody asks a question a plan or a proposed change is about
    Then the plan is shown as proven by nobody, or with how it last went, who says so and why
    And a result counts only when the plan had reached that asker before it
    And no second plan is made when that plan covers the question and did not fail
    And a gap the plan does not cover is still named, and helpers still look
    And the change is shown with "not checked yet", and other lookups see neither

  # proves: "finding 4: every model call runs without MCP servers and with only its own tools", "the web helper gets no files and the file helper gets no web", "what the web helper is sent holds no path, link, address, host or id, and not the question"
  @integration
  Scenario: Each model call gets only what it needs
    When the loop calls a model
    Then it has no MCP servers and only the tools named for that call
    And the web helper is sent neither our files nor our paths, links or ids

  # proves: "a failed lookup is still logged", "stage two refuses a record the asker did not use, a text without steps, and a leaking body"
  @integration
  Scenario: Failures are said, not hidden
    When the lookup fails or the writer's reply is unsafe
    Then the log says so and nothing is saved

  # proves: "a helper that is killed does not leave the asker waiting", "wait says so when a retry stops before it has a result, and does not repeat the last try's"
  @integration
  Scenario: A helper dies
    When a helper is killed
    Then the asker's wait ends soon and says how to start it again

  # proves: "20 agents opening at once lose nothing and mix no lines", "two identical closes in the same second are two events", "list shows open ones with age, and survives a broken and an unterminated line", "secrets never reach the log, and a long question is cut"
  @integration
  Scenario: Many agents share one log
    When 20 agents write at once
    Then every line is whole, and no obvious secret is in it

  # proves: "review closes from the transcript, overrules a false worked, and lists what to fix", "review does not take the agent's word, an invented quote, or a missing transcript", "a very short quote is no proof"
  @integration
  Scenario: The review trusts the transcript, not the agent
    When an agent closed with "worked" and no tool result shows it
    Then the promise is open again

  # proves: "a later use seen in the transcript puts a plan on the librarian's list; the asker's word, or a job done another way, does not", "a plan that did its own job is listed for the librarian with promise and session, also when a step was changed", "a plan that worked is listed as a plan, also when the records folder is called changes", "a plan that failed is named as what to fix, and missing work is never sent off to be written as a procedure", "finding 1: work done before the second answer came does not confirm the plan it brought", "an empty command confirms no draft, also when a tool call was empty"
  @integration
  Scenario: A plan worked
    When an asker was given the plan and the transcript then shows its steps running and the outcome
    Then the review lists it for the librarian to write up, with the promise and session, and writes nothing
