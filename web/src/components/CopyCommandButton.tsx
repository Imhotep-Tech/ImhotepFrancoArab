"use client";

import { useState } from "react";

export function CopyCommandButton({ command }: { command: string }) {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(command);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };

  return (
    <button
      type="button"
      className="sample-chip"
      onClick={handleCopy}
      aria-label="Copy build command"
    >
      {copied ? "Copied!" : "Copy"}
    </button>
  );
}
