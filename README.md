# Exercism's GitHub Actions

A collection of custom GitHub actions used throughout Exercism.

## Reusable workflow: configlet

The `configlet` reusable workflow can be used to easily run [configlet][configlet] commands.
Currently, two commands are supported:

- `configlet lint`: check if a track's configuration files are properly structured (see [the docs][configlet-lint])
- `configlet fmt`: check if the track's files are properly formatted

On pull requests, the workflow fails if the PR removes an exercise from `config.json` (or changes its uuid).
To retire an exercise, keep its entry in `config.json` and set `"status": "deprecated"`.

### Inputs

The commands can be enabled or disabled via two boolean inputs:

| Name   | Description          | Type      | Required | Default |
| ------ | -------------------- | --------- | -------- | ------- |
| `lint` | Run `configlet lint` | `boolean` | No       | `true`  |
| `fmt`  | Run `configlet fmt`  | `boolean` | No       | `false` |

### Example: default (only linting)

```yaml
name: Configlet

on:
  pull_request:
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: read

jobs:
  configlet:
    uses: exercism/github-actions/.github/workflows/configlet.yml@main
```

Note that the worklow will take care of everything, including checking out the code.
We've also explicitly set the permissions to just reading contents.

### Example: run linting and formatting

```yaml
name: Configlet

on:
  pull_request:
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: read

jobs:
  configlet:
    uses: exercism/github-actions/.github/workflows/configlet.yml@main
    with:
      fmt: true
```

### Example: only formatting

```yaml
name: Configlet

on:
  pull_request:
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: read

jobs:
  configlet:
    uses: exercism/github-actions/.github/workflows/configlet.yml@main
    with:
      lint: false
      fmt: true
```

## Reusable workflow: docker-build-push-image

The `docker-build-push-image` reusable workflow can be used to easily build and push a repository's Docker image to AWS ECR and/or Docker Hub.

### Inputs

Which registry you want the built image to be pushed to can be enabled or disabled via two boolean inputs:

| Name         | Description        | Type      | Required | Default |
| ------------ | ------------------ | --------- | -------- | ------- |
| `aws_ecr`    | Push to AWS ECR    | `boolean` | False    | `true`  |
| `docker_hub` | Push to Docker Hub | `boolean` | False    | `true`  |

### Secrets

These are the secrets that the workflow requires:

| Name                 | Description                                           | Type     | Required |
| -------------------- | ----------------------------------------------------- | -------- | -------- |
| `AWS_ACCOUNT_ID`     | The AWS account ID used to determine the ECR registry | `string` | Yes      |
| `AWS_REGION`         | The AWS region used to determine the ECR registry     | `string` | Yes      |
| `DOCKERHUB_USERNAME` | The username used to log into Docker Hub              | `string` | Yes      |
| `DOCKERHUB_PASSWORD` | The password used to log into Docker Hub              | `string` | Yes      |

### Logging into AWS ECR

The workflow logs into AWS ECR with an AWS role, using GitHub's OpenID Connect token.
By default it uses the `github-tooling-publish` role.
To use a different role, pass its name in the `aws_role` input, as the [deploy-lambda example](#reusable-workflow-deploy-lambda) does.
To get the OpenID Connect token, every calling workflow must grant the `id-token: write` permission, as the examples below do.

### Example: default (push to AWS ECR and Docker Hub)

```yaml
name: Build and Push Docker image

on:
  pull_request:
    branches:
      - main
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: write
  id-token: write

jobs:
  build-and-push-image:
    uses: exercism/github-actions/.github/workflows/docker-build-push-image.yml@main
    secrets:
      AWS_ACCOUNT_ID: ${{secrets.AWS_ACCOUNT_ID}}
      AWS_REGION: ${{secrets.AWS_REGION}}
      DOCKERHUB_USERNAME: ${{secrets.DOCKERHUB_USERNAME}}
      DOCKERHUB_PASSWORD: ${{secrets.DOCKERHUB_PASSWORD}}
```

### Example: only push to AWS ECR

```yaml
name: Build and Push Docker image

on:
  pull_request:
    branches:
      - main
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: write
  id-token: write

jobs:
  build-and-push-image:
    uses: exercism/github-actions/.github/workflows/docker-build-push-image.yml@main
    with:
      docker_hub: false
    secrets:
      AWS_ACCOUNT_ID: ${{secrets.AWS_ACCOUNT_ID}}
      AWS_REGION: ${{secrets.AWS_REGION}}
      DOCKERHUB_USERNAME: ${{secrets.DOCKERHUB_USERNAME}}
      DOCKERHUB_PASSWORD: ${{secrets.DOCKERHUB_PASSWORD}}
```

### Example: only push to Docker Hub

```yaml
name: Build and Push Docker image

on:
  pull_request:
    branches:
      - main
  push:
    branches:
      - main
  workflow_dispatch:

permissions:
  contents: write
  id-token: write

jobs:
  build-and-push-image:
    uses: exercism/github-actions/.github/workflows/docker-build-push-image.yml@main
    with:
      aws_ecr: false
    secrets:
      AWS_ACCOUNT_ID: ${{secrets.AWS_ACCOUNT_ID}}
      AWS_REGION: ${{secrets.AWS_REGION}}
      DOCKERHUB_USERNAME: ${{secrets.DOCKERHUB_USERNAME}}
      DOCKERHUB_PASSWORD: ${{secrets.DOCKERHUB_PASSWORD}}
```

## Reusable workflow: deploy-lambda

The `deploy-lambda` reusable workflow can be used to easily deploy a lambda function to AWS ECR.

### Inputs

There are the input parameters:

| Name            | Description                        | Type     | Required |
| --------------- | ---------------------------------- | -------- | -------- |
| `function_name` | The name of the function to deploy | `string` | True     |

### Secrets

These are the secrets that the workflow requires:

| Name             | Description                                           | Type     | Required |
| ---------------- | ----------------------------------------------------- | -------- | -------- |
| `AWS_ACCOUNT_ID` | The AWS account ID used to determine the ECR registry | `string` | Yes      |
| `AWS_REGION`     | The AWS region used to determine the ECR registry     | `string` | Yes      |

### Deploying with an AWS role

The workflow deploys the function with the calling repo's AWS role, using GitHub's OpenID Connect token.
The role is named `github-<repo name>`, such as `github-rosetta` for the `exercism/rosetta` repo.
To get the token, the calling job must grant the `id-token: write` permission, as the example below does.

### Example: default

```yaml
name: Push Docker images to DockerHub and ECR and deploy to AWS

on:
  push:
    branches:
      - main
  pull_request:
  workflow_dispatch:

permissions:
  contents: write
  id-token: write

jobs:
  build-and-push-image:
    uses: exercism/github-actions/.github/workflows/docker-build-push-image.yml@main
    with:
      aws_role: github-snippet-extractor
    secrets:
      AWS_ACCOUNT_ID: ${{secrets.AWS_ACCOUNT_ID}}
      AWS_REGION: ${{secrets.AWS_REGION}}
      DOCKERHUB_USERNAME: ${{secrets.DOCKERHUB_USERNAME}}
      DOCKERHUB_PASSWORD: ${{secrets.DOCKERHUB_PASSWORD}}

  deploy-lambda:
    uses: exercism/github-actions/.github/workflows/deploy-lambda.yml@main
    needs: build-and-push-image
    permissions:
      id-token: write
    with:
      function_name: snippet_extractor
    secrets:
      AWS_ACCOUNT_ID: ${{secrets.AWS_ACCOUNT_ID}}
      AWS_REGION: ${{secrets.AWS_REGION}}
```

Note that the deploy lambda workflow depends on the Docker image already having been pushed to ECR, which is done in the `build-and-push-image` job.

## Reusable workflow: labels

The `labels` reusable workflow can be used to sync the repository's labels via its `.github/labels.yml` file.

### Example

```yaml
name: Tools

on:
  push:
    branches:
      - main
    paths:
      - .github/labels.yml
      - .github/workflows/sync-labels.yml
  workflow_dispatch:
  schedule:
    - cron: 0 0 1 * * # First day of each month

permissions:
  issues: write

jobs:
  sync-labels:
    uses: exercism/github-actions/.github/workflows/labels.yml@main
```

## Reusable workflow: sorted

The `sorted` reusable workflow checks if the practice exercises on a track are sorted.

### Extra fields

Some extra fields are added to the exercise data for sorting.

* `bucket` is added, which indicates the difficulty "bucket" or "displayed" difficulty (easy, medium, hard).
* `lowercase_name` is added to allow sorting by exercise name, case insensitive.

### Inputs

The workflow takes a single input, `ordering` (required), that determines how sorting works.
The `ordering` input is passed to `sort_by()` and must be a valid JQ path expression.

Some valid ordering values:

* **".name"**: sort alphabetically by the displayed name
* **".lowercase_name"**: sort alphabetically (case insensitive) by the displayed name
* **".slug"**: sort alphabetically by the slug
* **".bucket"**: sort by the difficulty bucket (easy, medium, hard)
* **".bucket, .slug"**: sort by the difficulty bucket then by slug
* **".difficulty"**: sort by the difficulty value (1, 2, 3, ... 10)
* **".difficulty, .name"**: sort by the difficulty then by name
* **".difficulty, .slug"**: sort by the difficulty then by slug

### Example

```yaml
name: Exercise order

on:
  pull_request:
    branches:
      - main

permissions:
  contents: read

jobs:
  call-gha-workflow:
    name: check
    uses: exercism/github-actions/.github/workflows/sorted.yml@main
    with:
      ordering: ".bucket, .slug"
```

## Reusable workflow: link-checker

The `link-checker` reusable workflow calls [Lychee][lychee] and creates an issue if any problematic links are reported.

### Inputs

None.

### Example

To run this on a monthly schedule, in your track repo add this workflow:

```yaml
name: Check Links

on:
  workflow_dispatch:
  schedule:
    - cron: 0 0 15 * * # 15th day of each month

jobs:
  call-gha-workflow:
    uses: exercism/github-actions/.github/workflow/link-checker.yml@main
```

## Reusable workflow: test-runner

The `test-runner` reusable workflow tests a track's example solutions with the track's own test runner.
It uses the published Docker image, which is the one that students' solutions run in.

When a pull request changes an exercise, the workflow copies the example solution (or the exemplar, for a concept exercise) over the stub and runs the test runner on it.
The solution must pass within 1 minute.
If an exercise fails, the log names it and shows the test runner's output.

The workflow also tests an exercise when the pull request changes its status in the track's `config.json` from `wip` or `deprecated` to a live one.

The workflow skips:

- exercises where the pull request only changes the docs, approaches or articles
- exercises with the status `deprecated` or `wip` in the track's `config.json`

The check passes straight away if there are no exercises to test, or if the track has no live test runner (`status.test_runner` isn't `true` in its `config.json`).

### Inputs

None.

### Example

```yaml
name: Test Runner

on:
  pull_request:

permissions:
  contents: read

jobs:
  test-runner:
    uses: exercism/github-actions/.github/workflows/test-runner.yml@main
```

The check is called `test-runner / test-runner` on the pull request.

## Reusable workflow: npm-publish

The `npm-publish` reusable workflow builds, tests and publishes a repository's npm packages when a version tag is pushed.
It uses npm's [trusted publishing][npm-trusted-publishing], so the repository doesn't need an npm token.

### Inputs

| Name              | Description                                                                        | Type     | Required | Default |
| ----------------- | ---------------------------------------------------------------------------------- | -------- | -------- | ------- |
| `package_manager` | The tool that installs, builds and tests the repository: `npm`, `bun` or `pnpm`    | `string` | No       | `npm`   |
| `packages`        | The folders of the packages to publish, separated by spaces, in publishing order   | `string` | No       | `.`     |
| `build`           | A command that builds the packages, for repositories where installing doesn't      | `string` | No       | (none)  |
| `node_version`    | The version of Node to use                                                         | `string` | No       | `24`    |

### Setup

1. npm only lets an existing package have a trusted publisher, so publish the first version by hand.
2. Set up the trusted publisher, naming the repository and its own workflow file (`publish.yml` in the example below).
   npm expires it if nothing is published within two days.
3. To release, push a tag that matches the version in `package.json`, such as `v1.2.3`.

### Example

```yaml
name: Publish

on:
  push:
    tags: ["v*"]

permissions:
  contents: read
  id-token: write

jobs:
  publish:
    uses: exercism/github-actions/.github/workflows/npm-publish.yml@main
    with:
      package_manager: bun
```

[configlet]: https://exercism.org/docs/building/configlet
[configlet-lint]: https://exercism.org/docs/building/configlet/lint
[lychee]: https://github.com/lycheeverse/lychee#readme
[npm-trusted-publishing]: https://docs.npmjs.com/trusted-publishers
