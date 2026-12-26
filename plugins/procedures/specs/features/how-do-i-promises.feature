# Coverage map for /how-do-i: ask, second answer, close, nightly review. Not
# executable: each Scenario carries a "# proves:" comment naming the bats test
# in plugins/procedures/hooks/tests/how-do-i-promises.bats.

Feature: One plain question, the steps, and what is missing
  Every question is an open promise in an append-only log. What the library
  lacks is looked for later and saved as "Not checked yet" until a use of it
  is proven.

  # proves: "ask prints the answer, says nothing is missing, and gives the id and the close command"
  @integration
  Scenario: The library has the answer
    When an agent asks a question the library covers
    Then it gets the steps, their records, "Nothing missing" and the command to close it

  # proves: "nothing in the library is logged as a missing procedure and starts stage two", "a helper may not ask: no loop", "at most two helpers run at once, and never without memory"
  @integration
  Scenario: The library has nothing
    When an agent asks a question no record covers
    Then it is told so at once, and at most two helpers at a time look for it
    And a helper cannot ask the library again

  # proves: "stage two saves a new procedure as a draft marked not checked yet, and commits it", "stage two never rewrites an existing procedure: it adds a proposed change", "the web helper gets no files and the file helper gets no web"
  @integration
  Scenario: The second answer is saved
    When the helpers find it
    Then a new procedure is a marked draft, and an existing one gets a marked proposed change

  # proves: "a failed lookup is still logged", "stage two refuses a record the asker did not use, a bad name, and a leaking body"
  @integration
  Scenario: Failures are said, not hidden
    When the lookup fails or the writer's reply is unsafe
    Then the log says so and no record is written

  # proves: "20 agents opening at once lose nothing and mix no lines", "list shows open ones with age, and survives a broken and an unterminated line", "secrets never reach the log, and a long question is cut"
  @integration
  Scenario: Many agents share one log
    When 20 agents write at once
    Then every line is whole, and no obvious secret is in it

  # proves: "review closes from the transcript, overrules a false worked, and lists what to fix", "review does not take the agent's word, an invented quote, or a missing transcript", "the mark goes away after a use that worked, seen by the review, and only then"
  @integration
  Scenario: The review trusts the transcript, not the agent
    When an agent closed with "worked" and no tool result shows it
    Then the promise is open again and the mark stays
