# 🐳 docker-mssql-cli

> Interactive PowerShell 7 CLI tool to manage Microsoft SQL Server databases running inside Docker containers.

---

## ✨ Features

- 🔍 Auto-detect MSSQL Docker containers
- 🔐 Credential prompt with login validation
- 📦 Backup databases (.bak export to host)
- ♻️ Restore databases from .bak files
- 📃 List user databases
- 🗑 Safely drop databases
- 🔄 Switch between containers
- 🎨 Colored interactive CLI interface

---

## 🛠 Requirements

- PowerShell 7+
- Docker
- Running MSSQL container (official image recommended)

---

## 🚀 Usage

```powershell
pwsh .\docker-mssql-cli.ps1
```

The script will:

1. Detect MSSQL containers
2. Ask for credentials
3. Open interactive menu

---

## 📦 Supported Operations

| Operation        | Description                      |
| ---------------- | -------------------------------- |
| Restore Database | Restore from .bak into container |
| Backup Database  | Create backup and copy to host   |
| List Databases   | List user-created databases      |
| Drop Database    | Drop selected database safely    |
| Container Switch | Change active MSSQL container    |

---

## 🔐 Security Notice

Default credentials are intended for development environments only.
Do not use default SA passwords in production.

---

## 🧱 Project Structure

```
docker-mssql-cli.ps1
README.md
LICENSE
```

---

## 📌 Roadmap

- [ ] Config file support
- [ ] Logging system
- [ ] Multi-container profile support
- [ ] Export/Import settings
- [ ] Go binary version (future idea)

---

## 📄 License

MIT License

---

## 👨‍💻 Author

Developed as a lightweight DevOps utility for Docker-based MSSQL environments.
