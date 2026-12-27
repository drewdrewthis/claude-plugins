# Coverage map for /how-do-i: ask, second answer, close, nightly review. Not
# executable: each Scenario carries a "# proves:" comment naming the bats test
# in plugins/procedures/hooks/tests/how-do-i-promises.bats.

Feature: One plain question, the steps, and what is missing
  Every question is an open promise in an append-only log. What the library
  lacks is looked for later and kept as a draft marked "Not checked yet",
  outside the library, until somebody moves it in.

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

  # proves: "stage two saves a new procedure as one private draft marked not checked yet, library untouched", "stage two never touches an existing procedure: the change is a separate file naming it", "finding 2: helpers saving at the same time all succeed", "finding 3: someone's unfinished edit in the same procedure is left alone", "finding 5: the next ordinary save shares nothing a helper wrote"
  @integration
  Scenario: The second answer is a draft outside the library
    When the helpers find it
    Then it is one marked file in the drafts folder, and no library file or commit changes
    And a change to an existing procedure is a separate file that names it

  # proves: "the next asker gets a helper's draft, marked by the script; other lookups never see it", "a proposed change is shown marked with its procedure, counts as used, and is not asked for again"
  @integration
  Scenario: The next asker sees drafts, always marked
    When somebody asks a question a draft or a proposed change is about
    Then it is shown with "not checked yet", and other lookups do not see it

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
    Then the log says so and no draft is written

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

  # proves: "a later use seen in the transcript makes a draft ready to move; the asker's word, or a job done another way, does not", "finding 1: reading the second answer does not confirm the draft it brought", "an empty command confirms no draft, also when a tool call was empty"
  @integration
  Scenario: A draft is ready to move
    When a later asker was given the draft and the transcript shows its steps running and the outcome
    Then the review lists it as ready to move into the library, and moves nothing
