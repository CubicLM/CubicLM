part of '../../text_processing_toolkit_service.dart';

TptResult? _runTptDevelopmentTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'benchmark-builder':
      return _tptBenchmarkBuilder(v);
    case 'git-cheatsheet':
      return _tptGitCheatsheetTool(v);
    case 'port-generator':
      return _tptPortGenerator(v);
    case 'crontab-gen':
      return _tptCrontabGen(v);
    case 'chmod-calc':
      return _tptChmodCalc(v);
    case 'email-normalizer':
      return _tptEmailNormalizer(v);
    case 'tailwind-cheatsheet':
      return _tptTailwindCheatsheetTool(v);
  }
  return null;
}

TptResult _tptCheatsheet({
  required String title,
  required String query,
  required List<List<String>> rows,
}) {
  final q = query.trim().toLowerCase();
  final filtered = rows
      .where((r) => q.isEmpty || r[0].toLowerCase().contains(q) || r[1].toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('$title (${filtered.length} entries)');
  sb.writeln('─' * 60);
  for (final r in filtered) {
    sb.writeln('${r[0].padRight(34)} ${r[1]}');
  }
  if (filtered.isEmpty) {
    sb.writeln('No matching entries.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${filtered.length} cheatsheet entr${filtered.length == 1 ? 'y' : 'ies'} listed.',
  );
}

const List<List<String>> _tptGitCheatsheet = [
  ['git init', 'Create an empty Git repository'],
  ['git clone <url>', 'Clone a repository into a new directory'],
  ['git status', 'Show the working tree status'],
  ['git add <file>', 'Stage a specific file'],
  ['git add .', 'Stage all changes in the current directory'],
  ['git add -p', 'Interactively stage hunks'],
  ['git commit -m "msg"', 'Commit staged changes with a message'],
  ['git commit --amend', 'Modify the last commit (message or staged changes)'],
  ['git log --oneline --graph --all', 'Compact commit history graph for all branches'],
  ['git log -p <file>', 'Show commit history with patches for a file'],
  ['git show <commit>', 'Show a commit and its diff'],
  ['git diff', 'Show unstaged changes'],
  ['git diff --staged', 'Show staged changes'],
  ['git diff main..feature', 'Compare two branches'],
  ['git branch', 'List local branches'],
  ['git branch -a', 'List local and remote branches'],
  ['git branch -d <name>', 'Delete a merged branch'],
  ['git branch -D <name>', 'Force-delete a branch'],
  ['git switch <branch>', 'Switch to a branch'],
  ['git switch -c <branch>', 'Create and switch to a new branch'],
  ['git checkout -- <file>', 'Discard working tree changes to a file'],
  ['git restore <file>', 'Restore a file from the index'],
  ['git restore --staged <file>', 'Unstage a file'],
  ['git reset --soft HEAD~1', 'Undo last commit, keep changes staged'],
  ['git reset --mixed HEAD~1', 'Undo last commit, keep changes unstaged'],
  ['git reset --hard HEAD~1', 'Discard last commit and all changes'],
  ['git revert <commit>', 'Create a new commit that reverts a commit'],
  ['git merge <branch>', 'Merge a branch into the current branch'],
  ['git merge --abort', 'Abort an in-progress merge'],
  ['git rebase <branch>', 'Reapply commits on top of another branch'],
  ['git rebase -i HEAD~n', 'Interactively edit the last n commits'],
  ['git rebase --continue', 'Continue rebase after resolving conflicts'],
  ['git cherry-pick <commit>', 'Apply a commit from another branch'],
  ['git stash', 'Save uncommitted changes on the stash'],
  ['git stash push -m "msg"', 'Stash with a descriptive message'],
  ['git stash list', 'List stash entries'],
  ['git stash pop', 'Apply and drop the latest stash'],
  ['git stash apply', 'Apply the latest stash without dropping it'],
  ['git remote -v', 'List remotes and URLs'],
  ['git remote add origin <url>', 'Add a remote named origin'],
  ['git fetch --all --prune', 'Fetch all remotes and prune deleted refs'],
  ['git pull', 'Fetch and integrate changes from the tracked remote'],
  ['git pull --rebase', 'Fetch and rebase local commits on top'],
  ['git push', 'Push the current branch'],
  ['git push -u origin <branch>', 'Push and set upstream tracking'],
  ['git push --force-with-lease', 'Safely force-push after checking remote state'],
  ['git tag -a v1.0 -m "release"', 'Create an annotated tag'],
  ['git tag -l', 'List tags'],
  ['git push --tags', 'Push all tags'],
  ['git blame <file>', 'Show who last modified each line'],
  ['git shortlog -sn', 'Commit count by author'],
  ['git reflog', 'Show the reference log (recovery)'],
  ['git clean -fd', 'Remove untracked files and directories'],
  ['git bisect start', 'Start a binary search for a bad commit'],
  ['git worktree add ../path branch', 'Check out a branch in a separate worktree'],
  ['git submodule update --init --recursive', 'Initialize and update submodules'],
  ['git config --global user.name "Name"', 'Set global Git author name'],
  ['git config --global user.email "mail"', 'Set global Git author email'],
  ['git ls-files', 'List tracked files'],
  ['git rev-parse --abbrev-ref HEAD', 'Print the current branch name'],
];

String _tptCronMonthName(int m) => const [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December',
    ][(m - 1).clamp(0, 11)];

String _tptCronDowName(int d) => const [
      'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    ][d % 7];

const List<List<String>> _tptTailwindCheatsheet = [
  ['flex', 'display: flex'],
  ['inline-flex', 'display: inline-flex'],
  ['grid', 'display: grid'],
  ['hidden', 'display: none'],
  ['block', 'display: block'],
  ['inline-block', 'display: inline-block'],
  ['items-center', 'align-items: center'],
  ['items-start', 'align-items: flex-start'],
  ['items-end', 'align-items: flex-end'],
  ['items-stretch', 'align-items: stretch'],
  ['justify-center', 'justify-content: center'],
  ['justify-between', 'justify-content: space-between'],
  ['justify-start', 'justify-content: flex-start'],
  ['justify-end', 'justify-content: flex-end'],
  ['flex-col', 'flex-direction: column'],
  ['flex-row', 'flex-direction: row'],
  ['flex-wrap', 'flex-wrap: wrap'],
  ['flex-1', 'flex: 1 1 0%'],
  ['flex-none', 'flex: none'],
  ['grow', 'flex-grow: 1'],
  ['shrink-0', 'flex-shrink: 0'],
  ['gap-4', 'gap: 1rem'],
  ['gap-x-4', 'column-gap: 1rem'],
  ['gap-y-4', 'row-gap: 1rem'],
  ['grid-cols-2', 'grid-template-columns: repeat(2, minmax(0, 1fr))'],
  ['grid-cols-3', 'grid-template-columns: repeat(3, minmax(0, 1fr))'],
  ['grid-cols-12', 'grid-template-columns: repeat(12, minmax(0, 1fr))'],
  ['col-span-2', 'grid-column: span 2 / span 2'],
  ['p-4', 'padding: 1rem'],
  ['px-4', 'padding-left: 1rem; padding-right: 1rem'],
  ['py-4', 'padding-top: 1rem; padding-bottom: 1rem'],
  ['pt-2', 'padding-top: 0.5rem'],
  ['pb-2', 'padding-bottom: 0.5rem'],
  ['pl-2', 'padding-left: 0.5rem'],
  ['pr-2', 'padding-right: 0.5rem'],
  ['m-4', 'margin: 1rem'],
  ['mx-auto', 'margin-left: auto; margin-right: auto'],
  ['my-2', 'margin-top: 0.5rem; margin-bottom: 0.5rem'],
  ['mt-4', 'margin-top: 1rem'],
  ['mb-4', 'margin-bottom: 1rem'],
  ['ml-2', 'margin-left: 0.5rem'],
  ['mr-2', 'margin-right: 0.5rem'],
  ['space-y-4', 'margin-block-start: 1rem for sibling elements'],
  ['w-full', 'width: 100%'],
  ['w-1/2', 'width: 50%'],
  ['w-screen', 'width: 100vw'],
  ['min-w-0', 'min-width: 0px'],
  ['max-w-md', 'max-width: 28rem'],
  ['max-w-lg', 'max-width: 32rem'],
  ['max-w-xl', 'max-width: 36rem'],
  ['max-w-2xl', 'max-width: 42rem'],
  ['h-full', 'height: 100%'],
  ['h-screen', 'height: 100vh'],
  ['min-h-screen', 'min-height: 100vh'],
  ['relative', 'position: relative'],
  ['absolute', 'position: absolute'],
  ['fixed', 'position: fixed'],
  ['sticky', 'position: sticky'],
  ['inset-0', 'inset: 0px'],
  ['top-0', 'top: 0px'],
  ['bottom-0', 'bottom: 0px'],
  ['left-0', 'left: 0px'],
  ['right-0', 'right: 0px'],
  ['z-10', 'z-index: 10'],
  ['z-50', 'z-index: 50'],
  ['overflow-hidden', 'overflow: hidden'],
  ['overflow-auto', 'overflow: auto'],
  ['rounded', 'border-radius: 0.25rem'],
  ['rounded-md', 'border-radius: 0.375rem'],
  ['rounded-lg', 'border-radius: 0.5rem'],
  ['rounded-full', 'border-radius: 9999px'],
  ['border', 'border-width: 1px'],
  ['border-2', 'border-width: 2px'],
  ['border-t', 'border-top-width: 1px'],
  ['border-gray-200', 'border-color: rgb(229 231 235)'],
  ['shadow', 'box-shadow: 0 1px 3px rgb(0 0 0 / 0.1)'],
  ['shadow-md', 'box-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.1)'],
  ['shadow-lg', 'box-shadow: 0 10px 15px -3px rgb(0 0 0 / 0.1)'],
  ['bg-white', 'background-color: rgb(255 255 255)'],
  ['bg-black', 'background-color: rgb(0 0 0)'],
  ['bg-transparent', 'background-color: transparent'],
  ['bg-blue-500', 'background-color: rgb(59 130 246)'],
  ['text-white', 'color: rgb(255 255 255)'],
  ['text-black', 'color: rgb(0 0 0)'],
  ['text-gray-500', 'color: rgb(107 114 128)'],
  ['text-sm', 'font-size: 0.875rem; line-height: 1.25rem'],
  ['text-base', 'font-size: 1rem; line-height: 1.5rem'],
  ['text-lg', 'font-size: 1.125rem; line-height: 1.75rem'],
  ['text-xl', 'font-size: 1.25rem; line-height: 1.75rem'],
  ['text-2xl', 'font-size: 1.5rem; line-height: 2rem'],
  ['font-normal', 'font-weight: 400'],
  ['font-medium', 'font-weight: 500'],
  ['font-semibold', 'font-weight: 600'],
  ['font-bold', 'font-weight: 700'],
  ['italic', 'font-style: italic'],
  ['underline', 'text-decoration-line: underline'],
  ['line-through', 'text-decoration-line: line-through'],
  ['uppercase', 'text-transform: uppercase'],
  ['lowercase', 'text-transform: lowercase'],
  ['capitalize', 'text-transform: capitalize'],
  ['truncate', 'overflow: hidden; text-overflow: ellipsis; white-space: nowrap'],
  ['text-center', 'text-align: center'],
  ['text-left', 'text-align: left'],
  ['text-right', 'text-align: right'],
  ['tracking-tight', 'letter-spacing: -0.025em'],
  ['leading-none', 'line-height: 1'],
  ['leading-relaxed', 'line-height: 1.625'],
  ['opacity-50', 'opacity: 0.5'],
  ['opacity-100', 'opacity: 1'],
  ['transition', 'transition-property: color, background-color, border-color, …; transition-duration: 150ms'],
  ['duration-300', 'transition-duration: 300ms'],
  ['ease-in-out', 'transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1)'],
  ['hover:bg-blue-600', 'background-color: rgb(37 99 235) on :hover'],
  ['focus:outline-none', 'outline: 2px solid transparent; outline-offset: 2px on :focus'],
  ['dark:bg-gray-900', 'background-color: rgb(17 24 39) in dark mode'],
  ['sm:text-lg', 'font-size: 1.125rem at ≥640px'],
  ['md:grid-cols-2', 'grid-template-columns: repeat(2, minmax(0, 1fr)) at ≥768px'],
  ['lg:px-8', 'padding-left/right: 2rem at ≥1024px'],
  ['xl:max-w-6xl', 'max-width: 72rem at ≥1280px'],
  ['2xl:text-3xl', 'font-size: 1.875rem at ≥1536px'],
];
