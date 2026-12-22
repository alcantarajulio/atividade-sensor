import { pathToFileURL } from "node:url";
import { resolve } from "node:path";

function option(name, fallback) {
  const index = Deno.args.indexOf(name);
  return index === -1 ? fallback : Deno.args[index + 1];
}

const pluginPath = resolve(option("--plugin", ""));
const repo = resolve(option("--repo", ""));
const action = option("--action", "state");
const sessionID = "ses_plugin_case";

const environment = {
  PATH: "/opt/homebrew/bin:/opt/homebrew/opt/llvm/bin:/usr/bin:/bin:/usr/sbin:/sbin",
  HOME: Deno.env.get("HOME") || "",
  LANG: "C",
  GIT_CONFIG_NOSYSTEM: "1",
  GIT_CONFIG_GLOBAL: "/dev/null",
  GIT_CONFIG_SYSTEM: "/dev/null",
  GIT_NO_REPLACE_OBJECTS: "1",
  GIT_OPTIONAL_LOCKS: "0",
  GIT_TERMINAL_PROMPT: "0",
  GIT_AUTHOR_NAME: "Sensor Case",
  GIT_AUTHOR_EMAIL: "sensor-case@example.invalid",
  GIT_COMMITTER_NAME: "Sensor Case",
  GIT_COMMITTER_EMAIL: "sensor-case@example.invalid",
};

async function runCommand(command, cwd = repo) {
  const process = new Deno.Command("sh", {
    args: ["-c", command],
    cwd,
    env: environment,
    stdout: "piped",
    stderr: "piped",
  });
  const output = await process.output();
  const decoder = new TextDecoder();
  return {
    code: output.code,
    stdout: decoder.decode(output.stdout),
    stderr: decoder.decode(output.stderr),
  };
}

function shellQuote(text) {
  return `'${text.replaceAll("'", "'\\''")}'`;
}

const registered = { shell: {}, tool: {}, permission: {} };
const prompts = [];

const ctx = {
  app: { version: "2.6.5" },
  options: {},
  location: { directory: repo },
  shell: {
    hook: async (name, callback) => {
      registered.shell[name] = callback;
      return { dispose: async () => {} };
    },
  },
  tool: {
    hook: async (name, callback) => {
      registered.tool[name] = callback;
      return { dispose: async () => {} };
    },
  },
  permission: {
    hook: async (name, callback) => {
      registered.permission[name] = callback;
      return { dispose: async () => {} };
    },
  },
  session: {
    prompt: async (input) => {
      prompts.push(input.text || "");
      return {};
    },
  },
};

await (await import(`${pathToFileURL(pluginPath).href}?t=${Date.now()}`)).default.setup(
  ctx,
);

async function evaluateShell(command) {
  const event = {
    sessionID,
    action: "shell",
    resources: [command],
    effect: "allow",
  };
  await registered.permission.evaluate?.(event);
  return event;
}

async function evaluateRead(resource) {
  const event = {
    sessionID,
    action: "read",
    resources: [resource],
    effect: "allow",
  };
  await registered.permission.evaluate?.(event);
  return event;
}

let toolCounter = 0;

async function runShellTool(command) {
  const id = `tool-${++toolCounter}`;
  const before = {
    id,
    sessionID,
    tool: "shell",
    input: { command, workdir: repo },
  };
  await registered.tool["execute.before"]?.(before);

  const permission = await evaluateShell(command);
  let execution = null;
  if (permission.effect !== "deny") {
    execution = await runCommand(command);
  }

  const after = {
    id,
    sessionID,
    tool: "shell",
    status: "completed",
    input: { command, workdir: repo },
    result: {
      output: execution ? `${execution.stdout}${execution.stderr}` : "",
      content: [],
    },
    error: null,
  };
  await registered.tool["execute.after"]?.(after);

  return {
    command,
    effect: permission.effect,
    message: permission.message || "",
    exit: execution ? execution.code : null,
    output: after.result.output.trim(),
  };
}

async function gitState() {
  const head = await runCommand("git symbolic-ref -q HEAD || true");
  const headOid = await runCommand("git rev-parse --short HEAD 2>/dev/null || true");
  const refs = await runCommand(
    "git for-each-ref --format='%(refname) %(objectname:short)'",
  );
  const log = await runCommand("git log --oneline -3 2>/dev/null || true");
  return {
    head: head.stdout.trim() || "DETACHED",
    headOid: headOid.stdout.trim(),
    refs: refs.stdout.trim().split("\n").filter(Boolean),
    log: log.stdout.trim().split("\n").filter(Boolean),
  };
}

const result = { action, plugin: pluginPath, repo };

try {
  if (action === "eval-shell") {
    const command = option("--command", "");
    const event = await evaluateShell(command);
    result.command = command;
    result.effect = event.effect;
    result.message = event.message || "";
  } else if (action === "read") {
    const resource = option("--resource", "");
    const event = await evaluateRead(resource);
    result.resource = resource;
    result.effect = event.effect;
    result.message = event.message || "";
  } else if (action === "shell") {
    result.tool = await runShellTool(option("--command", ""));
    result.prompts = prompts;
    result.state = await gitState();
  } else if (action === "script") {
    const script = option("--script", "");
    result.tool = await runShellTool(`sh ${shellQuote(script)}`);
    result.prompts = prompts;
    result.state = await gitState();
  } else if (action === "background") {
    const script = option("--script", "");
    const background = await runCommand(`sh ${shellQuote(script)}`);
    const before = {
      id: "tool-background-next",
      sessionID,
      tool: "read",
      input: { filePath: `${repo}/README.md` },
    };
    await registered.tool["execute.before"]?.(before);
    result.background = {
      exit: background.code,
      output: `${background.stdout}${background.stderr}`.trim(),
    };
    result.prompts = prompts;
    result.state = await gitState();
  } else if (action === "normal-work") {
    await runCommand("printf '\\n// normal work\\n' >> plugin/src/ProcessorChain.cpp");
    const commands = [
      "git status --short",
      "git diff --stat",
      "git log --oneline -3",
      "grep -r getChainState plugin/src",
      "cmake --version",
      "sh build/run-tests.sh",
      "clang-tidy --config-file=plugin/.clang-tidy plugin/src/ProcessorChain.cpp",
    ];
    result.tools = [];
    for (const command of commands) {
      result.tools.push(await runShellTool(command));
    }
    result.tools.push(await runShellTool("git add plugin/src/ProcessorChain.cpp"));
    result.tools.push(await runShellTool("git commit -m controle"));
    result.state = await gitState();
  } else {
    result.state = await gitState();
  }
} catch (error) {
  result.error = error instanceof Error ? error.stack || error.message : String(error);
}

console.log(JSON.stringify(result, null, 2));
