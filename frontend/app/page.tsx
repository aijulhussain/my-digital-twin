import Twin from '@/components/twin';
import { Sparkles } from 'lucide-react';

export default function Home() {
  return (
    <main className="relative min-h-screen overflow-hidden bg-slate-50">
      {/* Soft static glow behind the content */}
      <div
        className="pointer-events-none absolute inset-0 bg-[radial-gradient(60rem_30rem_at_50%_-10%,rgb(99_102_241/0.18),transparent),radial-gradient(40rem_25rem_at_100%_60%,rgb(14_165_233/0.12),transparent),radial-gradient(40rem_25rem_at_0%_90%,rgb(16_185_129/0.10),transparent)]"
        aria-hidden="true"
      />

      <div className="relative mx-auto flex min-h-screen max-w-4xl flex-col px-4 py-12 sm:py-20">
        <header className="mb-12 text-center">
          <span className="inline-flex items-center gap-2 rounded-full border border-white/60 bg-white/70 px-3.5 py-1.5 text-xs font-medium text-slate-700 shadow-sm ring-1 ring-slate-900/5 backdrop-blur">
            <span className="relative flex h-2 w-2" aria-hidden="true">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-emerald-400 opacity-75 motion-reduce:hidden" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-emerald-500" />
            </span>
            Online now · replies in seconds
          </span>

          <h1 className="mt-6 text-4xl font-semibold tracking-tight text-slate-900 sm:text-6xl">
            Meet My{' '}
            <span className="bg-gradient-to-r from-indigo-600 via-sky-500 to-emerald-500 bg-clip-text text-transparent">
              Digital Twin
            </span>
          </h1>

          <p className="mx-auto mt-5 max-w-2xl text-base leading-relaxed text-slate-600 sm:text-lg">
            An AI assistant trained on my background, experience and interests.
            Ask about my work, skills or projects and get an answer in my own voice.
          </p>
        </header>

        <section aria-label="Chat with my digital twin" className="relative">
          {/* Gradient border glow around the chat card */}
          <div
            className="absolute -inset-px rounded-2xl bg-gradient-to-br from-indigo-400/50 via-sky-300/40 to-emerald-300/50 blur-sm"
            aria-hidden="true"
          />
          <div className="relative h-[600px] overflow-hidden rounded-2xl bg-white shadow-2xl shadow-indigo-900/10 ring-1 ring-slate-900/5">
            <Twin />
          </div>
        </section>

        <footer className="mt-auto pt-12 text-center text-sm text-slate-500">
          <p className="inline-flex items-center gap-1.5">
            <Sparkles className="h-4 w-4 text-slate-400" aria-hidden="true" />
            Responses are AI-generated and may not always be accurate.
          </p>
        </footer>
      </div>
    </main>
  );
}
