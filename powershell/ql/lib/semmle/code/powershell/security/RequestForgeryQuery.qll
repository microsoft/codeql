/**
 * Provides taint tracking configurations for reasoning about
 * server-side request forgery vulnerabilities (CWE-918).
 *
 * Note, for performance reasons: only import this file if
 * `RequestForgeryFlow` or `AzureSdkRequestForgeryFlow` is needed, otherwise
 * `RequestForgeryCustomizations` should be imported instead.
 */

import powershell
import semmle.code.powershell.dataflow.TaintTracking
import RequestForgeryCustomizations::RequestForgery
import semmle.code.powershell.dataflow.DataFlow

private module Config implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof Source }

  predicate isSink(DataFlow::Node sink) { sink instanceof Sink }

  predicate isBarrier(DataFlow::Node node) { node instanceof Sanitizer }

  predicate isAdditionalFlowStep(DataFlow::Node node1, DataFlow::Node node2) {
    additionalTaintStep(node1, node2)
  }

  predicate allowImplicitRead(DataFlow::Node node, DataFlow::ContentSet cs) {
    node.(Sink).allowImplicitRead(cs)
  }
}

/**
 * Taint-tracking for reasoning about server-side request forgery vulnerabilities.
 */
module RequestForgeryFlow = TaintTracking::Global<Config>;

private module AzureSdkConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof Source }

  predicate isSink(DataFlow::Node sink) { sink instanceof AzureSdkSink }

  predicate isBarrier(DataFlow::Node node) { node instanceof Sanitizer }

  predicate isAdditionalFlowStep(DataFlow::Node node1, DataFlow::Node node2) {
    additionalTaintStep(node1, node2)
  }

  predicate allowImplicitRead(DataFlow::Node node, DataFlow::ContentSet cs) {
    node.(AzureSdkSink).allowImplicitRead(cs)
  }
}

/**
 * Taint-tracking for reasoning about server-side request forgery vulnerabilities
 * against Azure services, through Azure SDK clients and Az cmdlets.
 */
module AzureSdkRequestForgeryFlow = TaintTracking::Global<AzureSdkConfig>;
