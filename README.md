# Claude CLI Setup with OpenRouter

## 1. Get an OpenRouter API Key

- Open your browser and go to [OpenRouter](https://openrouter.ai)
- Click **Sign up** and sign in using **GitHub**
- After signing in, you should land on the home screen. Click **Get API Key**
- Copy the API key
  > **⚠️ IMPORTANT:** Store this key in a file — you will need it twice during setup.

## 2. Configure PowerShell Profile

Open a **terminal** and run:

```powershell
if (!(Test-Path -Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force
}
```

Then open the profile file in Notepad:

```powershell
notepad $PROFILE
```

Copy and paste the following content into the file:

```powershell
$env:OPENROUTER_API_KEY = ""
$env:ANTHROPIC_MODEL = "@preset/production-preset"
$env:ANTHROPIC_BASE_URL = "https://openrouter.ai/api"
$env:ANTHROPIC_AUTH_TOKEN = $env:OPENROUTER_API_KEY
$env:ANTHROPIC_API_KEY = ""   # explicitly empty
```

- **Edit only the `OPENROUTER_API_KEY`** line — paste your saved API key between the quotes.
- Press `Ctrl + S` to save the file.

## 3. Reload Profile & Install Claude CLI

- Open a **new terminal**, or if you already have one open, run:
  ```powershell
  . $PROFILE
  ```
- Run the installation command:
  ```powershell
  irm https://claude.ai/install.ps1 | iex
  ```
- Choose your preferred theme.
- Accept the terms. When asked if Claude can have permission to access the folder, allow it.

## 4. Install Required Plugins

Run each of these commands inside the Claude CLI:

```
/plugin install context7@claude-plugins-official
```

Press **Enter** on “Install for you (user scope)”

```
/plugin install playwright@claude-plugins-official
```

Press **Enter** on “Install for you (user scope)”

```
/plugin install superpowers@claude-plugins-official
```

Press **Enter** on “Install for you (user scope)”

```
/plugin marketplace add thedotmack/claude-mem
/plugin install claude-mem
```

Press **Enter** on “Install for you (user scope)”

Finally, exit the Claude CLI:

```
/exit
```

## 5. Configure Claude Web Interface

- Go to [localhost:37777](http://localhost:37777)
- Click the **settings icon** in the top-left corner
- Scroll down and toggle **on**:
  - Read cost
  - Work investment
  - Savings
- In the **Advanced** section:
  - Change **AI Provider** to `openRouter`
  - Paste your saved API key into **OpenRouter API Key**
    > _(Now you can delete the file where you stored the key – it’s no longer needed)_
  - Change **OpenRouter model** to `openrouter/free`
- Click **Save**

## 6. Run Claude Again

Back in the terminal, simply run:

```
claude
```

> **Remember:** Always use `/exit` to quit the Claude CLI – **do not** use `Ctrl + C`.

You’re all set!
