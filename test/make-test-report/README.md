# Generate HTML report from JUnit XML files and upload as GitHub artifact

* Scans the specified directory for JUnit report files,
* parses and generates HTML report from them,
* uploads the HTML report as GitHub artifact for viewing,
* adds a link to this HTML report artifact to GitHub job summary,
* adds a small summary graph with number of passed and failed tests by means of
  [test-summary/action](https://github.com/test-summary/action).

## Recommended permissions

The action doesn't require any specific permission.

```yaml
permissions: { }
```

## Inputs

| Input                     | Description                             | Required | Default                          |
|---------------------------|-----------------------------------------|----------|----------------------------------|
| `directory`               | Directory with JUnit XML files.         | yes      |                                  |
| `output-file`             | Path of the output HTML file.           | no       |                                  |
| `report-title`            | Title to put in the HTML report file.   | no       |                                  |
| `artifact-retention-days` | How many days to store the report file. | no       | `0` (use repository default)     |
| `show-preview`            | Which tests to show in GitHub summary.  | no       | `'fail'` (only the failing ones) |

## Outputs

None.

## Usage

```yaml
jobs:
  unit-tests:
    name: My unit tests
    steps:
      # ... run tests, producing JUnit XML under junit-reports/ ...

      - name: Publish Test Report
        uses: stackrox/actions/make-test-report@main
        if: always()
        with:
          directory: junit-reports
          report-title: My unit tests
```
