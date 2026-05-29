# Product

## Register

product

## Users

Developers and AI-assisted engineering users who maintain local Git repositories with many branches and worktrees. They are usually trying to understand topology, worktree location, dirty state, and upstream divergence quickly while staying inside a native macOS workflow.

## Product Purpose

GitScope is a native macOS SwiftUI app for visualizing local Git commit topology, branches, remote refs, and worktrees. It exists to make multi-worktree repositories understandable without reading terminal output, while keeping all operations lightweight and safe.

## Brand Personality

Precise, calm, technical. The interface should feel like a focused topology instrument: native, fast, graph-first, and trustworthy under dense repository state.

## Anti-references

Do not look like a full Git client with push, pull, merge, rebase, reset, or branch deletion controls. Do not look like a generic SaaS dashboard, a decorative glass demo, or a blank gray utility window. Avoid hiding worktree state in secondary panels.

## Design Principles

Graph first, panels second.

Expose worktree state directly where the commit topology lives.

Use Liquid Glass as depth and focus, not decoration.

Prefer dense, legible, native controls over marketing-style composition.

Every Git mutation must be explicit, contextual, and reversible by user intent.

## Accessibility & Inclusion

Target strong contrast for graph lanes, commit text, status badges, and action controls. Do not rely on color alone for dirty, locked, detached, ahead, behind, remote-only, or no-worktree states. Keep motion minimal and state-driven, with no page-load choreography.
